defmodule Tore.Deals do
  require Logger
  alias Tore.{Alerts, Basics, Household, Repo, Scope, Shop, Streams}
  alias Tore.Deals.{Deal, HouseholdStore, Parsers, Store}
  alias Tore.Prices.Products
  alias Tore.Recipes.Ingredient
  import Ecto.Query

  @http Application.compile_env(:tore, :http_client)

  # How sure Jev must be that an offer isn't for the household for it to be folded away.
  @sure 0.5

  # What a store says of an offer, which a later read of it replaces.
  @offer_fields [
    :store_location,
    :brand,
    :size,
    :price,
    :quantity,
    :price_unit,
    :regular_price,
    :comparison_price,
    :comparison_unit,
    :offer_condition,
    :valid_from,
    :section,
    :source
  ]

  @doc """
  Stores offers, each week's as its own row. An offer without an end date is taken to run to
  Sunday, as ICA's do. The same offer seen again is stored as it is now, and listed again if it
  was withdrawn.
  """
  @spec upsert_deals([map()]) :: {:ok, integer()} | {:error, term()}
  def upsert_deals(deals) do
    now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    sunday = this_sunday()

    rows =
      deals
      |> Enum.filter(
        &(not is_nil(&1[:store]) and not is_nil(&1[:product_name]) and not is_nil(&1[:chain]))
      )
      |> Enum.map(fn d ->
        d
        |> Map.put_new(:source, :scraped)
        |> Map.update(:valid_until, sunday, &(&1 || sunday))
        |> Map.merge(%{withdrawn_on: nil, inserted_at: now, updated_at: now})
      end)

    {count, _} =
      Repo.insert_all(Deal, rows,
        on_conflict: {:replace, @offer_fields ++ [:withdrawn_on, :updated_at]},
        conflict_target: [:chain, :store, :product_name, :valid_until]
      )

    {:ok, count}
  end

  defp this_sunday, do: Tore.Clock.today() |> Streams.monday() |> Date.add(6)

  # A read is what the store offers now for each end date it has offers for: one it no longer
  # lists under that date is withdrawn. Another week's offers, which the read doesn't cover, stay.
  defp withdraw_missing(chain, store, deals) do
    sunday = this_sunday()
    now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)

    deals
    |> Enum.group_by(&(&1[:valid_until] || sunday), & &1[:product_name])
    |> Enum.each(fn {until, names} ->
      from(d in Deal,
        where:
          d.chain == ^chain and d.store == ^store and d.valid_until == ^until and
            is_nil(d.withdrawn_on) and d.product_name not in ^Enum.reject(names, &is_nil/1)
      )
      |> Repo.update_all(set: [withdrawn_on: Tore.Clock.today(), updated_at: now])
    end)
  end

  @doc "Current deals at the stores the household uses and has switched on."
  @spec list_current(Scope.t()) :: [Deal.t()]
  def list_current(%Scope{} = scope) do
    scope
    |> valid_from(Tore.Clock.today())
    |> where([d], is_nil(d.withdrawn_on))
    |> all(scope)
  end

  @doc """
  The deals that can count for a week starting `week_start` or later (`in_week?/2`): those still
  running on its Monday or later and seen by `as_of` (a UTC moment), at the stores the household
  uses and has switched on.
  """
  @spec running_since(Scope.t(), Date.t(), NaiveDateTime.t()) :: [Deal.t()]
  def running_since(
        %Scope{} = scope,
        %Date{} = week_start,
        as_of \\ NaiveDateTime.utc_now()
      ) do
    scope
    |> valid_from(week_start)
    |> where([d], d.inserted_at <= ^as_of)
    # withdrawn_on is the household's date; as_of is UTC.
    |> where([d], is_nil(d.withdrawn_on) or d.withdrawn_on > ^withdrawn_by(as_of))
    |> all(scope)
  end

  @doc """
  Whether a deal counts for the week starting `week_start`: still running on its Monday or later,
  and seen before it ended. A past week is priced as it was, never from offers that came later.
  """
  @spec in_week?(Deal.t(), Date.t()) :: boolean()
  def in_week?(%Deal{} = deal, %Date{} = week_start),
    do: Date.compare(deal.valid_until, week_start) != :lt and seen_in_week?(deal, week_start)

  @doc "Whether a deal was seen before the week starting `week_start` ended."
  @spec seen_in_week?(Deal.t(), Date.t()) :: boolean()
  def seen_in_week?(%Deal{} = deal, %Date{} = week_start),
    do: NaiveDateTime.compare(deal.inserted_at, week_end(week_start)) == :lt

  defp withdrawn_by(as_of), do: as_of |> Tore.Clock.local() |> NaiveDateTime.to_date()

  @doc "The moment the week starting `week_start` ends: the next Monday at midnight."
  @spec week_end(Date.t()) :: NaiveDateTime.t()
  def week_end(%Date{} = week_start),
    do: NaiveDateTime.new!(Date.add(week_start, 7), ~T[00:00:00])

  defp valid_from(_scope, date) do
    from(d in Deal,
      join: s in Store,
      on: s.name == d.store,
      join: hs in HouseholdStore,
      on: hs.store_id == s.id and hs.scrape_enabled,
      where: d.valid_until >= ^date,
      distinct: true
    )
  end

  defp all(query, scope), do: Repo.all(query, Scope.repo_opts(scope))

  @typedoc """
  A deal on the page: `name` is what + puts on the list (the ingredient's name when the product
  is matched to one), `saving` what it saves over the regular price, `meal` the title of the
  meal that calls for it, a dinner or a lunch, and `stores` who has it: two of a chain often have
  the same offer, which is one entry.
  """
  @type entry :: %{
          deal: Deal.t(),
          name: String.t(),
          saving: Decimal.t() | nil,
          meal: String.t() | nil,
          stores: [String.t()],
          on_list?: boolean()
        }

  @doc """
  The Erbjudanden page for the week starting `week_start`, as of `today`. Current deals in groups:
  those a meal from today on calls for; those on something the household usually buys, a basic
  (`Tore.Basics`) or so Jev says (`Tore.Deals.Picks`); those Jev thinks they might want, surest
  first; those it isn't sure of; and those it's sure aren't for them. What it hasn't been asked
  about is in `sections`, as in the store, in the order the household walks it; `home` is what
  isn't groceries. `saving` is what the first two save together, the best deal per ingredient;
  `stores` the household's stores with their deals counted.
  """
  @spec page(Scope.t(), Date.t(), Date.t()) :: %{
          meals: [entry()],
          usual: [entry()],
          maybe: [entry()],
          sections: [{atom(), [entry()]}],
          others: [entry()],
          not_for_us: [entry()],
          home: [entry()],
          saving: Decimal.t(),
          stores: [%{store: HouseholdStore.t(), deals: non_neg_integer()}]
        }
  def page(%Scope{} = scope, %Date{} = week_start, %Date{} = today) do
    deals = list_current(scope)
    matches = Products.lookup(scope, Enum.map(deals, & &1.product_name))

    ingredients =
      from(i in Ingredient, where: i.id in ^(matches |> Map.values() |> Enum.reject(&is_nil/1)))
      |> Repo.all(Scope.repo_opts(scope))
      |> Map.new(&{&1.id, &1})

    meals = Shop.meals_for(scope, week_start, today)
    basics = MapSet.new(Basics.list(scope), & &1.basic.ingredient_id)
    list_id = Streams.shop_list(scope, week_start)

    entries =
      Enum.map(deals, fn deal ->
        ingredient = ingredients[matches[Ingredient.to_key(deal.product_name)]]

        %{
          deal: deal,
          ingredient: ingredient,
          name: if(ingredient, do: ingredient.name, else: deal.product_name),
          saving: saving(deal),
          meal: ingredient && meals[ingredient.key][:title]
        }
      end)

    entries = one_per_offer(entries)
    names = Enum.map(entries, & &1.name)
    missing = MapSet.new(Shop.not_on_list(scope, list_id, names))
    entries = Enum.map(entries, &Map.put(&1, :on_list?, not MapSet.member?(missing, &1.name)))

    {for_meals, rest} = Enum.split_with(entries, & &1.meal)

    picks = Tore.Deals.Picks.all(scope)
    kind = fn entry -> elem(picks[entry.deal.id] || {nil, 0}, 0) end
    confidence = fn entry -> elem(picks[entry.deal.id] || {nil, 0}, 1) end

    {usual, rest} =
      Enum.split_with(
        rest,
        &((&1.ingredient != nil and MapSet.member?(basics, &1.ingredient.id)) or
            kind.(&1) == :usual)
      )

    {maybe, rest} = Enum.split_with(rest, &(kind.(&1) == :maybe))
    {home, rest} = Enum.split_with(rest, &(not Deal.groceries?(&1.deal)))
    {unsorted, rest} = Enum.split_with(rest, &(kind.(&1) == nil))
    {not_for_us, others} = Enum.split_with(rest, &(kind.(&1) == :no and confidence.(&1) >= @sure))

    counts = Enum.frequencies_by(deals, & &1.store)

    %{
      meals: sorted(for_meals),
      usual: sorted(usual),
      maybe:
        maybe
        |> Enum.sort_by(&{-confidence.(&1), &1.name})
        |> Enum.map(&Map.delete(&1, :ingredient)),
      sections: by_section(unsorted, Shop.Walk.order(scope)),
      others: sorted(others),
      not_for_us: sorted(not_for_us),
      home: sorted(home),
      saving: best_per_ingredient(for_meals ++ usual),
      stores:
        for(hs <- list_stores(scope), do: %{store: hs, deals: Map.get(counts, hs.store.name, 0)})
    }
  end

  # The same offer at several stores, where it's worth the most.
  defp one_per_offer(entries) do
    entries
    |> Enum.sort_by(&{-Decimal.to_float(&1.saving || Decimal.new(0)), &1.deal.id})
    |> Enum.group_by(fn %{deal: deal} ->
      {Ingredient.to_key(deal.product_name), deal.brand, Deal.tag(deal), deal.valid_until}
    end)
    |> Enum.map(fn {_offer, [first | _] = same} ->
      Map.put(first, :stores, same |> Enum.map(& &1.deal.store) |> Enum.uniq())
    end)
  end

  # In the store's sections, each the biggest saving first. What the store doesn't say the section
  # of is where the household's own ingredient is.
  defp by_section(entries, order) do
    grouped =
      Enum.group_by(entries, fn %{deal: deal, ingredient: ingredient} ->
        String.to_existing_atom(deal.section || (ingredient && ingredient.category) || "other")
      end)

    for section <- order, entries = grouped[section], do: {section, sorted(entries)}
  end

  # What the offer saves over buying its quantity at the regular price, when both are known.
  defp saving(%Deal{price: price, regular_price: regular, quantity: quantity})
       when not is_nil(price) and not is_nil(regular) do
    saved = regular |> Decimal.mult(quantity) |> Decimal.sub(price)
    if Decimal.gt?(saved, 0), do: saved
  end

  defp saving(_deal), do: nil

  # Biggest saving first, then by name; deals without a known saving last.
  defp sorted(entries) do
    entries
    |> Enum.sort_by(&{is_nil(&1.saving), -Decimal.to_float(&1.saving || Decimal.new(0)), &1.name})
    |> Enum.map(&Map.delete(&1, :ingredient))
  end

  # Two offers on one ingredient, say this week's and next week's, are one saving, not two.
  defp best_per_ingredient(entries) do
    entries
    |> Enum.filter(& &1.saving)
    |> Enum.group_by(&if(&1.ingredient, do: &1.ingredient.id, else: &1.name), & &1.saving)
    |> Enum.map(fn {_id, savings} -> Enum.max(savings, Decimal) end)
    |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
  end

  @doc """
  What's on offer that a meal of the week calls for or the household usually buys, and isn't on
  the list yet: one deal per name, though two stores have it.
  """
  @spec to_add(Scope.t(), Date.t(), Date.t()) :: [entry()]
  def to_add(%Scope{} = scope, %Date{} = week_start, %Date{} = today) do
    page = page(scope, week_start, today)

    (page.meals ++ page.usual)
    |> Enum.reject(& &1.on_list?)
    |> Enum.uniq_by(& &1.name)
  end

  @doc """
  The best current deal on each of `names`, by the name's key (`Tore.Recipes.Ingredient.to_key/1`):
  the one that saves most, for what the household's stores have an offer on.
  """
  @spec on_offer(Scope.t(), [String.t()]) :: %{String.t() => Deal.t()}
  def on_offer(%Scope{} = scope, names) do
    wanted =
      from(i in Ingredient,
        where: i.key in ^Enum.map(names, &Ingredient.to_key/1),
        select: {i.id, i.key}
      )
      |> Repo.all(Scope.repo_opts(scope))
      |> Map.new()

    deals = if wanted == %{}, do: [], else: list_current(scope)
    matches = Products.lookup(scope, Enum.map(deals, & &1.product_name))

    deals
    |> Enum.group_by(&wanted[matches[Ingredient.to_key(&1.product_name)]])
    |> Map.delete(nil)
    |> Map.new(fn {key, deals} ->
      {key, Enum.max_by(deals, &(saving(&1) || Decimal.new(0)), Decimal)}
    end)
  end

  @history_days 26 * 7

  @doc "Which of `deal_ids` the store withdrew before they ended."
  @spec withdrawn(Scope.t(), [integer()]) :: MapSet.t(integer())
  def withdrawn(_scope, []), do: MapSet.new()

  def withdrawn(%Scope{} = scope, deal_ids) do
    from(d in Deal, where: d.id in ^deal_ids and not is_nil(d.withdrawn_on), select: d.id)
    |> all(scope)
    |> MapSet.new()
  end

  @doc "Deletes offers that ended more than half a year ago. Newer ones are the price history."
  @spec clear_expired() :: :ok
  def clear_expired do
    cutoff = Date.add(Tore.Clock.today(), -@history_days)
    Repo.delete_all(from d in Deal, where: d.valid_until < ^cutoff)
    :ok
  end

  @doc "The stores the household uses, oldest first, each with its `store` loaded."
  @spec list_stores(Scope.t()) :: [HouseholdStore.t()]
  def list_stores(%Scope{} = scope) do
    from(hs in HouseholdStore, order_by: hs.id, preload: :store)
    |> Repo.all(Scope.repo_opts(scope))
  end

  @doc """
  Adds a store from just its link, switched on. The backend supplies its name. A store another
  household already uses is shared rather than added twice.
  """
  @spec add_store(Scope.t(), String.t()) ::
          {:ok, HouseholdStore.t()} | {:error, :unsupported_store | Ecto.Changeset.t()}
  def add_store(%Scope{} = scope, url) do
    url = String.trim(url)

    with {:ok, parser} <- Parsers.for_url(url),
         uri = URI.parse(url),
         {:ok, name} <- parser.store_name(uri) do
      url = parser.canonical_url(uri)

      Repo.transaction(fn ->
        store =
          Repo.get_by(Store, url: url) ||
            Repo.insert!(Store.changeset(%Store{}, %{url: url, name: name}))

        %HouseholdStore{household_id: scope.household_id, store_id: store.id}
        |> HouseholdStore.changeset(%{})
        |> Repo.insert()
        |> case do
          {:ok, household_store} -> %{household_store | store: store}
          {:error, changeset} -> Repo.rollback(changeset)
        end
      end)
    end
  end

  @doc "Switches fetching the store's offers on or off for the household."
  @spec toggle_scraping(Scope.t(), integer()) ::
          {:ok, HouseholdStore.t()} | {:error, :not_found | Ecto.Changeset.t()}
  def toggle_scraping(%Scope{} = scope, id) do
    case Repo.get(HouseholdStore, id, Scope.repo_opts(scope)) do
      nil ->
        {:error, :not_found}

      household_store ->
        household_store
        |> HouseholdStore.changeset(%{scrape_enabled: !household_store.scrape_enabled})
        |> Repo.update()
    end
  end

  @doc "Stops the household using the store. The store stays for any other household using it."
  @spec remove_store(Scope.t(), integer()) ::
          {:ok, HouseholdStore.t()} | {:error, :not_found | Ecto.Changeset.t()}
  def remove_store(%Scope{} = scope, id) do
    case Repo.get(HouseholdStore, id, Scope.repo_opts(scope)) do
      nil -> {:error, :not_found}
      household_store -> household_store |> Repo.preload(:store) |> Repo.delete()
    end
  end

  @doc "Puts a store `remove_store/2` took down back where it was, switched on or off as it was."
  @spec restore_store(Scope.t(), HouseholdStore.t()) ::
          {:ok, HouseholdStore.t()} | {:error, Ecto.Changeset.t()}
  def restore_store(%Scope{household_id: id}, %HouseholdStore{household_id: id} = removed) do
    removed |> Ecto.put_meta(state: :built) |> HouseholdStore.changeset(%{}) |> Repo.insert()
  end

  @doc """
  Fetches each store some household has switched on, once however many households use it. Runs
  every morning, so offers a store adds during the week, and a newly added store's, show the next
  day.
  """
  @spec scrape_all() :: :ok
  def scrape_all do
    scopes = Enum.map(Household.list_ids(), &Scope.for_household/1)

    scopes
    |> Enum.flat_map(&switched_on_stores/1)
    |> Enum.uniq_by(& &1.id)
    |> Enum.each(&scrape_store/1)

    Enum.each(scopes, &match_products/1)
    Enum.each(scopes, &pick/1)
  end

  @doc """
  Fetches one of the household's stores now, as when it has just been added, so they see at once
  whether Tore can read it. Answers how many of its offers are current.
  """
  @spec read_store_now(Scope.t(), HouseholdStore.t()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def read_store_now(%Scope{} = scope, %HouseholdStore{store: %Store{} = store}) do
    with {:ok, _added} <- scrape_url(store.url, store.name) do
      match_products(scope)
      pick(scope)
      # Its page may have spelled its name better than its link did.
      %{name: name} = Repo.get!(Store, store.id)
      {:ok, Enum.count(list_current(scope), &(&1.store == name))}
    end
  end

  @doc """
  Whether every store the household has switched on has its offers for the week after `today`'s.
  True with no stores, as nothing is coming.
  """
  @spec coming_week_in?(Scope.t(), Date.t()) :: boolean()
  def coming_week_in?(%Scope{} = scope, %Date{} = today),
    do: scope |> switched_on_stores() |> Enum.all?(&coming_week?(&1, today))

  # A store's coming week is in when most of the offers its latest fetch this week added run past
  # this Sunday. A fetch adds its offers with one timestamp, so the latest timestamp is its batch.
  # This week's own offers are first seen this week too (on Monday's fetch); a few of them running
  # longer mustn't count, which is why it's most, not any.
  defp coming_week?(%Store{name: name}, today) do
    monday = Streams.monday(today)
    sunday = Date.add(monday, 6)

    added =
      from(d in Deal,
        where: d.store == ^name and d.inserted_at >= ^NaiveDateTime.new!(monday, ~T[00:00:00]),
        select: {d.inserted_at, d.valid_until}
      )
      |> Repo.all()

    case added do
      [] ->
        false

      added ->
        latest = added |> Enum.map(&elem(&1, 0)) |> Enum.max(NaiveDateTime)
        ends = for {^latest, until} <- added, do: until
        Enum.count(ends, &(Date.compare(&1, sunday) == :gt)) * 2 > length(ends)
    end
  end

  # Each household matches the offers it can use to its ingredients, once per product name. A name
  # nobody has matched costs a model call, so only groceries are asked about.
  defp match_products(scope) do
    case scope |> list_current() |> Enum.filter(&Deal.groceries?/1) do
      [] -> :ok
      deals -> Products.later(scope, Enum.map(deals, & &1.product_name))
    end
  end

  # Jev's guesses at the new offers. Without AI, a key or budget nothing is asked; a failed call is
  # asked again with the next fetch.
  defp pick(scope) do
    case Tore.Deals.Picks.sort(scope) do
      {:ok, _kept} ->
        :ok

      {:error, reason} when reason in [:ai_unavailable, :budget_exceeded, :no_key] ->
        :ok

      {:error, reason} ->
        Logger.warning(
          "deal picks failed for household #{scope.household_id}: #{inspect(reason)}"
        )
    end
  end

  defp switched_on_stores(scope) do
    from(hs in HouseholdStore, join: s in assoc(hs, :store), where: hs.scrape_enabled, select: s)
    |> Repo.all(Scope.repo_opts(scope))
  end

  @doc """
  Reads every store the household has switched on now, as the morning does, then matches and
  sorts what they offer. Answers how many offers are current, or the stores it couldn't read
  (the others are read all the same).
  """
  @spec read_stores_now(Scope.t()) :: {:ok, non_neg_integer()} | {:error, {:unread, [String.t()]}}
  def read_stores_now(%Scope{} = scope) do
    unread =
      for store <- switched_on_stores(scope),
          not match?({:ok, _}, scrape_url(store.url, store.name)),
          do: store.name

    match_products(scope)
    pick(scope)

    case unread do
      [] -> {:ok, length(list_current(scope))}
      names -> {:error, {:unread, names}}
    end
  end

  @spec scrape_url(String.t(), String.t()) :: {:ok, integer()} | {:error, term()}
  def scrape_url(url, store_name) do
    with {:ok, parser} <- Parsers.for_url(url),
         {:ok, html} <- @http.fetch(url, parser.headers()),
         {:ok, deals} <- parser.parse(html) do
      keep_logo(url, html)
      chain = parser.chain()
      store_name = spelled(url, store_name, deals)
      deals = Enum.map(deals, &Map.merge(&1, %{store: store_name, chain: chain}))

      case deals do
        [] ->
          Logger.warning("scrape returned 0 deals — parser may be broken",
            url: url,
            chain: chain
          )

          Alerts.scrape_zero_results(url, chain)
          {:ok, 0}

        _ ->
          {:ok, count} = upsert_deals(deals)
          withdraw_missing(chain, store_name, deals)
          {:ok, count}
      end
    end
  end

  # A link has a store's name without its å, ä and ö; its page has it as it's written.
  defp spelled(url, name, [%{store: written} | _]) when is_binary(written) and written != name do
    if Ingredient.to_key(written) == Ingredient.to_key(name) do
      Repo.transaction(fn ->
        Repo.update_all(from(s in Store, where: s.url == ^url), set: [name: written])
        Repo.update_all(from(d in Deal, where: d.store == ^name), set: [store: written])
      end)

      written
    else
      name
    end
  end

  defp spelled(_url, name, _deals), do: name

  # The page a store's offers are on has its logo too.
  defp keep_logo(url, html) do
    with logo when is_binary(logo) <- Tore.Deals.Logo.find(html, url),
         do: Repo.update_all(from(s in Store, where: s.url == ^url), set: [logo: logo])
  end

  defp scrape_store(store) do
    case scrape_url(store.url, store.name) do
      {:ok, count} ->
        Logger.info("scraped #{count} deals", store: store.name, url: store.url)

      {:error, reason} ->
        Logger.error("scrape failed",
          store: store.name,
          url: store.url,
          reason: inspect(reason)
        )

        Alerts.scrape_failed(store.url, reason)
    end
  end
end
