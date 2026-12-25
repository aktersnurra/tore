defmodule Tore.Pantry do
  import Ecto.Query
  alias Tore.{Repo, Scope}
  alias Tore.Pantry.{Expiry, Packs, PantryItem}
  alias Tore.Recipes.Ingredient

  @doc """
  Upsert a single canonicalised pantry belief.

  Expects an attrs map with `catalogue_name`, optional `matched_key`, plus
  `quantity`, `unit`, optional `pack_size` (in `unit`), `category`, `default_unit`, `provenance`, `last_seen_at`,
  and optional `shelf_life_days` and `expires_on`. See `Tore.Pantry.Expiry`.
  Resolves the ingredient by key (find-or-create), then finds its place among that ingredient's
  rows (`Tore.Pantry.Packs`): a package gets a row of its own, the rest goes on the pile, and a
  row that's used up starts over with what came in. The pantry row always shows the catalogue
  name — never the receipt's product variant.

  Returns `{:ok, item, :added | :bumped, before}`, where `before` is a bumped item's
  `before_image/1` and nil for an added one.
  """
  @spec upsert_belief(Scope.t(), map()) ::
          {:ok, PantryItem.t(), change(), map() | nil} | {:error, term()}
  def upsert_belief(%Scope{} = scope, attrs), do: upsert(scope, attrs, [])

  @typedoc "What a write did to a row: put it there, or changed one that was."
  @type change :: :added | :bumped

  @doc """
  What came in, or was seen, with `attrs` as for `upsert_belief/2`: several equal packs (1640 g,
  `pack_size` 820) become a row each. Answers every row it touched, as `upsert_belief/2` does.
  """
  @spec bring_in(Scope.t(), map()) ::
          {:ok, [{PantryItem.t(), change(), map() | nil}]} | {:error, term()}
  def bring_in(%Scope{} = scope, attrs) do
    ingredient = Repo.get_by(Ingredient, [key: ingredient_key(attrs)], Scope.repo_opts(scope))

    attrs
    |> with_amount()
    |> Packs.split(section(ingredient, attrs))
    |> Enum.reduce_while({:ok, []}, fn pack, {:ok, changes} ->
      # Two packs seen are two rows, so the second doesn't land on the first one's.
      case upsert(scope, pack, Enum.map(changes, fn {item, _, _} -> item.id end)) do
        {:ok, item, change, before} -> {:cont, {:ok, changes ++ [{item, change, before}]}}
        {:error, _} = error -> {:halt, error}
      end
    end)
  end

  # `taken`: the ids of rows that aren't this one's, whatever they hold.
  defp upsert(scope, attrs, taken) do
    attrs = with_amount(attrs)

    Repo.transaction(fn ->
      ingredient = find_or_create_ingredient(scope, attrs)
      rows = scope |> rows_of(ingredient.id) |> Enum.reject(&(&1.id in taken))

      case place(attrs, rows, section(ingredient, attrs)) do
        :new ->
          scope |> add_item(new_row(attrs, ingredient)) |> kept(:added, nil)

        {:again, item} ->
          # Used up and bought again it's a new pack: none of the old one's amount, date or place.
          item
          |> PantryItem.changeset(start_over(attrs, ingredient))
          |> Repo.update()
          |> kept(:bumped, before_image(item))

        {:onto, item} ->
          item |> bump_existing(attrs, ingredient) |> kept(:bumped, before_image(item))

        {:confirm, item} ->
          item
          |> bump_existing(%{attrs | quantity: nil}, ingredient)
          |> kept(:bumped, before_image(item))
      end
    end)
    |> case do
      {:ok, {item, :added, before}} ->
        # Something new in the pantry: Jev says how fast it goes, if nobody has asked yet.
        :ok = Tore.Pantry.Lasts.later(scope)
        {:ok, item, :added, before}

      {:ok, {item, change, before}} ->
        {:ok, item, change, before}

      {:error, _} = err ->
        err
    end
  end

  # A row the changeset refuses ends the write with why, for the run to fail on and log.
  defp kept({:ok, item}, change, before), do: {item, change, before}
  defp kept({:error, changeset}, _change, _before), do: Repo.rollback(changeset)

  defp with_amount(attrs) do
    %{quantity: nil, unit: nil}
    |> Map.merge(attrs)
    |> Map.update!(:quantity, &Tore.Types.decimal/1)
  end

  # What has a half-life and is likely eaten by now counts as used up, though nobody said so.
  defp place(attrs, rows, section) do
    now = DateTime.utc_now()
    today = Tore.Clock.today()

    {gone, left} =
      Enum.split_with(rows, &(PantryItem.effective_belief(&1, now, today) == :missing))

    if Expiry.bought?(attrs),
      do: Packs.place(attrs, left, gone, section),
      else: Packs.place_seen(attrs, left, gone, section)
  end

  # The ingredient's section, or what came in with it while the ingredient has none.
  defp section(%Ingredient{category: category}, _attrs) when category != nil, do: category
  defp section(_ingredient, attrs), do: attrs[:category]

  # An ingredient's rows, the oldest first.
  defp rows_of(scope, ingredient_id),
    do: scope |> list_inventory() |> Enum.filter(&(&1.ingredient_id == ingredient_id))

  @doc """
  One row seen again (`attrs` as for `upsert_belief/2`): which of several packages it is that
  there's so much left of. Returns as `upsert_belief/2` does.
  """
  @spec see_item(Scope.t(), integer(), map()) ::
          {:ok, PantryItem.t(), :bumped, map()} | {:error, term()}
  def see_item(%Scope{} = scope, item_id, attrs) do
    with {:ok, item} <- fetch_item(scope, item_id),
         item = Repo.preload(item, :ingredient),
         ingredient = item.ingredient || %Ingredient{},
         {:ok, seen} <- bump_existing(item, with_amount(attrs), ingredient),
         do: {:ok, seen, :bumped, before_image(item)}
  end

  defp expiry_attrs(current, attrs, ingredient) do
    {expires_at, expires_source} =
      Expiry.next(current, attrs, ingredient.shelf_life_days, Tore.Clock.today())

    %{expires_at: expires_at, expires_source: expires_source}
  end

  defp find_or_create_ingredient(scope, attrs) do
    key = ingredient_key(attrs)

    case Repo.get_by(Ingredient, [key: key], Scope.repo_opts(scope)) do
      nil ->
        %Ingredient{household_id: scope.household_id}
        |> Ingredient.changeset(%{
          name: attrs[:catalogue_name] || attrs[:name],
          key: key,
          category: attrs[:category],
          default_unit: attrs[:default_unit] || attrs[:unit],
          shelf_life_days: attrs[:shelf_life_days]
        })
        |> Repo.insert()
        |> case do
          {:ok, ingredient} -> ingredient
          {:error, changeset} -> Repo.rollback(changeset)
        end

      ing ->
        fill_shelf_life(ing, attrs[:shelf_life_days])
    end
  end

  defp ingredient_key(%{matched_key: key}) when is_binary(key) and key != "", do: key
  defp ingredient_key(attrs), do: Ingredient.to_key(attrs[:catalogue_name] || attrs[:name] || "")

  # Only fills a gap, so a correction from the household is never overwritten.
  # `change/2` rather than the changeset, which would re-derive the key.
  defp fill_shelf_life(%Ingredient{shelf_life_days: nil} = ingredient, days)
       when is_integer(days),
       do: ingredient |> Ecto.Changeset.change(shelf_life_days: days) |> Repo.update!()

  defp fill_shelf_life(ingredient, _days), do: ingredient

  # Pantry row always shows the ingredient's catalogue name — receipt-specific
  # variants (brand, pack size, fat percentage) live on the cost ledger, not
  # in the pantry.
  defp new_row(attrs, ingredient) do
    %{
      name: ingredient.name,
      quantity: attrs.quantity,
      unit: attrs.unit || ingredient.default_unit,
      pack_size: attrs[:pack_size],
      category: attrs[:category] || ingredient.category,
      provenance: attrs[:provenance] || "manual",
      last_seen_at: attrs[:last_seen_at] || now(),
      ingredient_id: ingredient.id
    }
    |> Map.merge(expiry_attrs(%{expires_at: nil, expires_source: nil}, attrs, ingredient))
  end

  # A used-up row as a new one: everything the old pack had is replaced.
  defp start_over(attrs, ingredient) do
    row = new_row(attrs, ingredient)

    Map.merge(row, %{
      added_at: Tore.Clock.today(),
      place: nil,
      belief: PantryItem.derive_belief(row.provenance)
    })
  end

  defp bump_existing(%PantryItem{} = item, attrs, ingredient) do
    {new_qty, new_unit} = next_quantity(item, attrs)

    next_provenance = attrs[:provenance] || item.provenance

    item
    |> PantryItem.changeset(
      %{
        quantity: new_qty,
        unit: new_unit,
        pack_size: pack_size(item, attrs),
        added_at: if(Expiry.bought?(attrs), do: Tore.Clock.today(), else: item.added_at),
        last_seen_at: attrs[:last_seen_at] || now(),
        provenance: next_provenance,
        belief: stronger_belief(item.belief, PantryItem.derive_belief(next_provenance)),
        # Used up and seen again, it's a new pack: it goes where its section puts it.
        place: if(item.belief == "missing", do: nil, else: item.place)
      }
      |> Map.merge(expiry_attrs(item, attrs, ingredient))
    )
    |> Repo.update()
  end

  # A new pack's size, given in the row's unit; otherwise the size the row knows.
  defp pack_size(item, %{pack_size: %Decimal{} = size} = attrs) do
    if units_compatible?(item.unit, attrs[:unit]), do: size, else: item.pack_size
  end

  defp pack_size(item, _attrs), do: item.pack_size

  # A photo shows what's there now, so it replaces what we knew. Every other
  # source reports what came in, so it adds. A photo with no readable quantity
  # tells us nothing about the amount.
  defp next_quantity(item, %{provenance: "vision", quantity: quantity} = attrs)
       when not is_nil(quantity),
       do: {quantity, attrs[:unit] || item.unit}

  defp next_quantity(item, attrs),
    do: merge_quantity(item.quantity, item.unit, attrs[:quantity], attrs[:unit])

  # Sum only when units are compatible (equal, or one side nil). A conflict
  # (existing "L", incoming "ml") would silently turn 1 L into 501 L —
  # worse than refusing the new quantity. On conflict we keep the existing
  # quantity & unit; the *signal* (we saw this thing again) still updates
  # last_seen_at / provenance / belief upstream.
  defp merge_quantity(existing_qty, existing_unit, incoming_qty, incoming_unit) do
    case {Tore.Types.decimal(existing_qty), Tore.Types.decimal(incoming_qty)} do
      {nil, q} ->
        {q, existing_unit || incoming_unit}

      {q, nil} ->
        {q, existing_unit || incoming_unit}

      {a, b} ->
        if units_compatible?(existing_unit, incoming_unit) do
          {Decimal.add(a, b), existing_unit || incoming_unit}
        else
          {existing_qty, existing_unit}
        end
    end
  end

  defp units_compatible?(nil, _), do: true
  defp units_compatible?(_, nil), do: true
  defp units_compatible?(a, b), do: String.downcase(a) == String.downcase(b)

  # Belief on bump never weakens: a confirmed row stays confirmed even when
  # a weaker signal (receipt → :probable) bumps the quantity.
  @belief_strength %{"missing" => 0, "uncertain" => 1, "probable" => 2, "confirmed" => 3}
  defp stronger_belief(a, b) do
    if Map.get(@belief_strength, b, 0) >= Map.get(@belief_strength, a, 0), do: b, else: a
  end

  defp now, do: DateTime.utc_now() |> DateTime.truncate(:second)

  # Taken as always in the house: nobody keeps a pantry row for them.
  @always_at_home MapSet.new(
                    ~w(vatten water salt peppar svartpeppar vitpeppar pepper black_pepper),
                    &Ingredient.to_key/1
                  )

  @typedoc "Something at home Tore is unsure is still there: as the dish names it, and its row."
  @type unsure :: %{name: String.t(), id: integer(), last_seen_at: DateTime.t() | nil}

  @doc """
  `names` (a dish's ingredients) split into what the pantry holds and what's missing, each in the
  order given, and which of what it holds Tore is unsure of (`unsure`, also in `have`): every
  package of it, when there are several, and the row named is the newest. Matched exactly by
  ingredient key, as the shopping list is, so a near miss counts as missing rather than as had.
  """
  @spec at_home(Scope.t(), [String.t()]) :: %{
          have: [String.t()],
          missing: [String.t()],
          unsure: [unsure()]
        }
  def at_home(%Scope{} = scope, names) do
    now = DateTime.utc_now()
    today = Tore.Clock.today()
    held = scope |> list_usable() |> Enum.group_by(&Ingredient.to_key(&1.name))
    {have, missing} = Enum.split_with(names, &at_home?(held, Ingredient.to_key(&1)))

    unsure =
      for name <- have,
          [_ | _] = rows <- [held[Ingredient.to_key(name)]],
          Enum.all?(rows, &(PantryItem.effective_belief(&1, now, today) == :uncertain)),
          newest = List.last(rows),
          do: %{name: name, id: newest.id, last_seen_at: newest.last_seen_at}

    %{have: have, missing: missing, unsure: unsure}
  end

  defp at_home?(held, key), do: Map.has_key?(held, key) or MapSet.member?(@always_at_home, key)

  @spec add_item(Scope.t(), map()) :: {:ok, PantryItem.t()} | {:error, Ecto.Changeset.t()}
  def add_item(%Scope{} = scope, attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    attrs =
      attrs
      |> Map.put_new(:added_at, Tore.Clock.today())
      |> Map.put_new(:provenance, "manual")
      |> Map.put_new(:last_seen_at, now)

    attrs = Map.put_new(attrs, :belief, PantryItem.derive_belief(attrs[:provenance]))

    %PantryItem{household_id: scope.household_id} |> PantryItem.changeset(attrs) |> Repo.insert()
  end

  @before_fields ~w(name ingredient_id quantity unit pack_size category place added_at expires_at expires_source provenance belief last_seen_at)a

  @doc "An item as `Tore.Harness.Undo` stores it, so a run can put it back."
  @spec before_image(PantryItem.t()) :: Tore.Harness.Undo.pantry_before()
  def before_image(%PantryItem{} = item), do: Map.take(item, @before_fields)

  @doc """
  Puts an item back as `before_image/1` found it, or removes it if the run created it
  (`:absent`). An item since removed comes back with its id; one already gone stays gone. A pile
  that someone has since started again under a new id is left as they started it, since one
  ingredient has one pile.
  """
  @spec restore_item(Scope.t(), integer(), Tore.Harness.Undo.pantry_before() | :absent) :: :ok
  def restore_item(%Scope{} = scope, item_id, :absent) do
    _ = remove_item(scope, item_id)
    :ok
  end

  def restore_item(%Scope{} = scope, item_id, before) do
    case Repo.get(PantryItem, item_id, Scope.repo_opts(scope)) do
      nil ->
        if not started_again?(scope, before) do
          %PantryItem{id: item_id, household_id: scope.household_id}
          |> Ecto.Changeset.change(before)
          |> Repo.insert!()
        end

      item ->
        item |> Ecto.Changeset.change(before) |> Repo.update!()
    end

    :ok
  end

  defp started_again?(_scope, %{ingredient_id: nil}), do: false

  defp started_again?(scope, %{ingredient_id: ingredient_id} = before) do
    section =
      Ingredient |> Repo.get(ingredient_id, Scope.repo_opts(scope)) |> section(before)

    not Packs.package?(before, section) and
      scope |> rows_of(ingredient_id) |> Enum.any?(&(not Packs.package?(&1, section)))
  end

  @spec remove_item(Scope.t(), integer()) :: :ok | {:error, :not_found}
  def remove_item(%Scope{} = scope, item_id) do
    case Repo.get(PantryItem, item_id, Scope.repo_opts(scope)) do
      nil -> {:error, :not_found}
      item -> Repo.delete(item) |> then(fn _ -> :ok end)
    end
  end

  @doc """
  Set or clear an item's expiry date by hand. The date stays until the item is
  bought again, and the days since it came in become the ingredient's shelf
  life, so the next guess is better.
  """
  @spec set_expiry(Scope.t(), integer(), Date.t() | nil) ::
          {:ok, PantryItem.t()} | {:error, :not_found | Ecto.Changeset.t()}
  def set_expiry(%Scope{} = scope, item_id, expires_at) do
    case Repo.get(PantryItem, item_id, Scope.repo_opts(scope)) do
      nil ->
        {:error, :not_found}

      item ->
        Repo.transaction(fn ->
          learn_shelf_life(scope, item, expires_at)

          item
          |> PantryItem.changeset(%{
            expires_at: expires_at,
            expires_source: expires_at && "manual"
          })
          |> Repo.update()
          |> case do
            {:ok, updated} -> updated
            {:error, changeset} -> Repo.rollback(changeset)
          end
        end)
    end
  end

  defp learn_shelf_life(scope, %PantryItem{ingredient_id: id} = item, %Date{} = expires_at)
       when not is_nil(id) do
    case Expiry.parse_shelf_life(Date.diff(expires_at, item.added_at)) do
      nil ->
        :ok

      days ->
        Ingredient
        |> Repo.get!(id, Scope.repo_opts(scope))
        |> Ecto.Changeset.change(shelf_life_days: days)
        |> Repo.update!()
    end
  end

  defp learn_shelf_life(_scope, _item, _expires_at), do: :ok

  @doc """
  What's in the pantry and still within its date, if it has one. A row believed missing (used up
  in a dinner, `use_up/2`, or likely eaten by now) isn't, until it's bought or seen again.
  """
  @spec list_usable(Scope.t()) :: [PantryItem.t()]
  def list_usable(%Scope{} = scope) do
    now = DateTime.utc_now()
    today = Tore.Clock.today()

    Enum.reject(
      list_inventory(scope),
      &(PantryItem.past_date?(&1, today) or
          PantryItem.effective_belief(&1, now, today) == :missing)
    )
  end

  # What outlasts one dinner: the flour, the spices, the soy sauce.
  @lasts ~w(dry_goods herbs_spices condiments)

  @typedoc "An ingredient a dinner took, with how much when the recipe says."
  @type use :: %{name: String.t(), quantity: Decimal.t() | nil, unit: String.t() | nil}

  @typedoc """
  A row `use_up/2` changed, as it was `before`, so `put_back/2` can undo it. `gone` when there's
  none of it left at home; a package used up with another still there isn't.
  """
  @type used :: %{
          id: integer(),
          name: String.t(),
          gone: boolean(),
          before: Tore.Harness.Undo.pantry_before()
        }

  @doc """
  A dinner was cooked with `uses`. Where the pantry's amount and the dinner's are in units of the
  same kind (`Tore.Prices.Units`: weights, volumes or counts), the dinner's is taken off the
  package that goes off first, then the next (`Tore.Pantry.Packs.take/2`), and what it ran out
  of is believed missing. Otherwise the first one the pantry held is used up, except what
  outlasts a dinner (dry goods, spices, condiments). Buying it again brings it back, as any
  stronger belief does. Returns what changed, for `put_back/2`.
  """
  @spec use_up(Scope.t(), [use()]) :: [used()]
  def use_up(%Scope{} = scope, uses) do
    wanted = Map.new(uses, &{Ingredient.to_key(&1.name), &1})

    scope
    |> list_usable()
    |> Repo.preload(:ingredient)
    |> Enum.group_by(&Ingredient.to_key(&1.name))
    |> Enum.flat_map(fn {key, rows} ->
      case Map.fetch(wanted, key) do
        {:ok, use} -> rows |> taken(use) |> Enum.map(&take(scope, &1))
        :error -> []
      end
    end)
  end

  defp taken(rows, use) do
    [first | _] = rows = Packs.first_to_go_off(rows)

    case Packs.take(rows, use) do
      :not_comparable -> if lasts?(first), do: [], else: [{first, :gone}]
      taken -> taken
    end
  end

  defp take(scope, {item, left}) do
    gone =
      case left do
        {:left, quantity} ->
          item
          |> Ecto.Changeset.change(quantity: quantity, last_seen_at: now())
          |> Repo.update!()

          false

        :gone ->
          run_out(scope, item)
      end

    %{id: item.id, name: item.name, gone: gone, before: before_image(item)}
  end

  # A row used up. The ingredient's last one stays, believed missing until it's bought again; with
  # another package there the row goes, so used-up ones don't gather. True when that was the last.
  defp run_out(scope, %PantryItem{} = item) do
    case other_rows(scope, item) do
      [] ->
        item |> Ecto.Changeset.change(belief: "missing", last_seen_at: now()) |> Repo.update!()
        true

      others ->
        :ok = remove_item(scope, item.id)
        Enum.all?(others, &(&1.belief == "missing"))
    end
  end

  defp other_rows(_scope, %PantryItem{ingredient_id: nil}), do: []

  defp other_rows(scope, %PantryItem{} = item),
    do: scope |> rows_of(item.ingredient_id) |> Enum.reject(&(&1.id == item.id))

  defp lasts?(%PantryItem{ingredient: %Ingredient{category: category}}), do: category in @lasts
  defp lasts?(_item), do: false

  @doc "Undoes `use_up/2`: each row as it was, also one that was used up and taken away."
  @spec put_back(Scope.t(), [used()]) :: :ok
  def put_back(%Scope{} = scope, used),
    do: Enum.each(used, &restore_item(scope, &1.id, &1.before))

  @doc """
  Something put away by hand on Hemma, as written ("2 l mjölk" read by `Tore.Shop.parse_line/1`):
  sure now, a package or on the pile as anything that comes in (`upsert_belief/2`). A name
  Tore hasn't learned yet, new or known without a section (one a recipe brought), is learned in
  the background, so it finds its group.
  """
  @spec put_away(Scope.t(), String.t(), Decimal.t() | nil, String.t() | nil) ::
          {:ok, PantryItem.t()} | {:error, term()}
  def put_away(%Scope{} = scope, name, quantity, unit) do
    matched_key =
      case Tore.Pantry.Match.ingredient(scope, {:name, name}) do
        {:ok, ingredient} -> ingredient.key
        :unknown -> nil
      end

    attrs = %{
      catalogue_name: name,
      matched_key: matched_key,
      quantity: quantity,
      unit: unit,
      provenance: "manual",
      last_seen_at: now()
    }

    with {:ok, item, _change, _before} <- upsert_belief(scope, attrs) do
      # Learning skips what has its section already, so a learned name costs nothing.
      :ok = Tore.Pantry.Learn.later(scope, [name])
      {:ok, item}
    end
  end

  @doc """
  Still there: seen now, so it's sure again. A date it has outlived goes, since the household
  says it's fine; nothing is learned from that.
  """
  @spec confirm_item(Scope.t(), integer()) :: {:ok, PantryItem.t()} | {:error, :not_found}
  def confirm_item(%Scope{} = scope, item_id) do
    with {:ok, item} <- fetch_item(scope, item_id) do
      outlived = PantryItem.past_date?(item, Tore.Clock.today())

      item
      |> Ecto.Changeset.change(
        Map.merge(
          %{belief: "confirmed", last_seen_at: now()},
          if(outlived, do: %{expires_at: nil, expires_source: nil}, else: %{})
        )
      )
      |> Repo.update()
    end
  end

  @doc "The pantry's rows for `name`, whatever Tore believes of them, the oldest first."
  @spec list_by_name(Scope.t(), String.t()) :: [PantryItem.t()]
  def list_by_name(%Scope{} = scope, name) do
    case Tore.Pantry.Match.ingredient(scope, {:name, name}) do
      {:ok, %Ingredient{id: id}} -> rows_of(scope, id)
      :unknown -> []
    end
  end

  @doc """
  Gone: believed missing, as after a dinner (`use_up/2`), until it's bought again. One of several
  packages is taken away instead, and `restore_item/3` brings it back.
  """
  @spec mark_gone(Scope.t(), integer()) :: {:ok, PantryItem.t()} | {:error, :not_found}
  def mark_gone(%Scope{} = scope, item_id) do
    with {:ok, item} <- fetch_item(scope, item_id) do
      :ok = learn_lasted(scope, item)
      _ = run_out(scope, item)
      {:ok, %{item | belief: "missing"}}
    end
  end

  # Gone: how long the pack lasted teaches how fast it goes, for what's eaten between meals. A
  # regular buy's rhythm moves halfway to it (so it's also on the list sooner or later); anything
  # else with a half-life learns its own days. What's only for cooking learns nothing, and so does
  # a row Tore had stopped believing in (a half-life or more since it was seen): then it lasted at
  # most that long, which would only ever slow the rhythm down.
  defp learn_lasted(_scope, %PantryItem{belief: "missing"}), do: :ok
  defp learn_lasted(_scope, %PantryItem{added_at: nil}), do: :ok
  defp learn_lasted(_scope, %PantryItem{ingredient_id: nil}), do: :ok

  defp learn_lasted(scope, %PantryItem{} = item) do
    opts = Scope.repo_opts(scope)
    today = Tore.Clock.today()
    lasted = max(Date.diff(today, item.added_at), 1)

    unseen =
      if item.last_seen_at, do: Date.diff(today, DateTime.to_date(item.last_seen_at)), else: 0

    basic =
      Repo.one(
        from(b in Tore.Basics.Basic,
          where: b.ingredient_id == ^item.ingredient_id and not b.stopped
        ),
        opts
      )

    if basic do
      if unseen < basic.interval_days do
        basic
        |> Ecto.Changeset.change(interval_days: halfway(basic.interval_days, lasted))
        |> Repo.update!()
      end
    else
      ingredient = Repo.get!(Ingredient, item.ingredient_id, opts)
      days = ingredient.lasts_days || Tore.Pantry.Lasts.half_life_days(ingredient.lasts)

      if days && unseen < days do
        ingredient |> Ecto.Changeset.change(lasts_days: halfway(days, lasted)) |> Repo.update!()
      end
    end

    :ok
  end

  defp halfway(days, lasted), do: max(round((days + lasted) / 2), 1)

  @typedoc "Something at home as it was, with how fast its food had been seen to go."
  @type snapshot :: %{before: Tore.Harness.Undo.pantry_before(), rhythm: term()}

  @doc """
  Something at home as it is now, for `restore/3` after the household changed it. Slut
  (`mark_gone/2`) teaches how long a pack lasts, and a slip of the finger shouldn't: without the
  rhythm, milk put back would be something Tore isn't sure of.
  """
  @spec snapshot(Scope.t(), PantryItem.t()) :: snapshot()
  def snapshot(%Scope{} = scope, %PantryItem{} = item),
    do: %{before: before_image(item), rhythm: rhythm(scope, item)}

  defp rhythm(_scope, %PantryItem{ingredient_id: nil}), do: nil

  defp rhythm(scope, %PantryItem{ingredient_id: id}) do
    opts = Scope.repo_opts(scope)

    %{
      ingredient: Repo.get!(Ingredient, id, opts).lasts_days,
      basic:
        Repo.one(
          from(b in Tore.Basics.Basic,
            where: b.ingredient_id == ^id and not b.stopped,
            select: {b.id, b.interval_days}
          ),
          opts
        )
    }
  end

  @doc "Puts something back as `snapshot/2` found it (Ångra)."
  @spec restore(Scope.t(), integer(), snapshot()) :: :ok
  def restore(%Scope{} = scope, item_id, %{before: before, rhythm: rhythm}) do
    opts = Scope.repo_opts(scope)

    with %{ingredient: days, basic: basic} <- rhythm do
      Repo.update_all(
        from(i in Ingredient, where: i.id == ^before.ingredient_id),
        [set: [lasts_days: days]],
        opts
      )

      with {id, interval} <- basic do
        Repo.update_all(
          from(b in Tore.Basics.Basic, where: b.id == ^id),
          [set: [interval_days: interval]],
          opts
        )
      end
    end

    restore_item(scope, item_id, before)
  end

  @doc "What's left after `by` steps: a pack when the item knows one, else a step of its unit."
  @spec left_after(PantryItem.t(), integer()) :: Decimal.t()
  def left_after(%PantryItem{} = item, by) do
    step = item.pack_size || Tore.Shop.amount_step(item.unit)

    (item.quantity || Decimal.new(0))
    |> Decimal.add(Decimal.mult(step, by))
    |> Decimal.max(0)
  end

  @doc """
  What's left of it, said by the household (some used without cooking through Tore): sure now,
  in the unit given, or its own when none is. Nothing left is gone.
  """
  @spec set_left(Scope.t(), integer(), Decimal.t(), String.t() | nil) ::
          {:ok, PantryItem.t()} | {:error, :not_found}
  def set_left(%Scope{} = scope, item_id, %Decimal{} = quantity, unit) do
    if Decimal.compare(quantity, 0) == :gt do
      with {:ok, item} <- fetch_item(scope, item_id) do
        item
        |> Ecto.Changeset.change(
          quantity: quantity,
          unit: unit || item.unit,
          belief: "confirmed",
          last_seen_at: now()
        )
        |> Repo.update()
      end
    else
      mark_gone(scope, item_id)
    end
  end

  @frozen_keeps_days 90
  @thawed_keeps_days 2

  @doc """
  Moved by the household to where it's kept (`PantryItem.places/0`), over where its section puts
  it. Into the freezer it keeps three months; out of it, thawed, two days at most. Both dates are
  guesses, and teach no shelf life.
  """
  @spec move(Scope.t(), integer(), String.t()) :: {:ok, PantryItem.t()} | {:error, term()}
  def move(%Scope{} = scope, item_id, place) do
    with {:ok, item} <- fetch_item(scope, item_id) do
      item = Repo.preload(item, :ingredient)
      today = Tore.Clock.today()

      item
      |> PantryItem.changeset(
        Map.merge(%{place: place}, moved_expiry(item, PantryItem.kept_in(item), place, today))
      )
      |> Repo.update()
    end
  end

  defp moved_expiry(_item, same, same, _today), do: %{}

  defp moved_expiry(item, _from, "freezer", today) do
    frozen = Date.add(today, @frozen_keeps_days)

    if item.expires_at && Date.after?(item.expires_at, frozen),
      do: %{},
      else: %{expires_at: frozen, expires_source: "estimate"}
  end

  defp moved_expiry(item, "freezer", _to, today) do
    thawed = Date.add(today, @thawed_keeps_days)

    if item.expires_at && Date.after?(item.expires_at, thawed),
      do: %{expires_at: thawed, expires_source: "estimate"},
      else: %{}
  end

  defp moved_expiry(_item, _from, _to, _today), do: %{}

  @spec fetch_item(Scope.t(), integer()) :: {:ok, PantryItem.t()} | {:error, :not_found}
  def fetch_item(%Scope{} = scope, item_id) do
    case Repo.get(PantryItem, item_id, Scope.repo_opts(scope)) do
      nil -> {:error, :not_found}
      item -> {:ok, item}
    end
  end

  @doc "Where Hemma hears that what's kept changed in the background (`changed/1`)."
  @spec topic(Scope.t()) :: String.t()
  def topic(%Scope{household_id: id}), do: "pantry:household:#{id}"

  @doc """
  Says what's kept changed in the background: a section learned, or Jev's answers kept. Hemma
  loads again.
  """
  @spec changed(Scope.t()) :: :ok
  def changed(%Scope{} = scope),
    do: Phoenix.PubSub.broadcast(Tore.PubSub, topic(scope), :pantry_changed)

  @doc "Everything kept, with its ingredient, which says where it belongs once learned."
  @spec list_kept(Scope.t()) :: [PantryItem.t()]
  def list_kept(%Scope{} = scope), do: scope |> list_inventory() |> Repo.preload(:ingredient)

  @doc """
  The names of what's kept that has no section yet (a name a recipe brought, never learned), so
  it sits in the cupboard until it's learned (`Tore.Pantry.Learn`).
  """
  @spec without_section(Scope.t()) :: [String.t()]
  def without_section(%Scope{} = scope) do
    for item <- list_kept(scope),
        item.ingredient == nil or item.ingredient.category == nil,
        do: item.name
  end

  @doc """
  Everything kept, by name and the oldest package first, each with its half-life when it's eaten between meals: the household's own
  rhythm when Basics has learned one, then the days it's been seen to last (`mark_gone/2`),
  otherwise Jev's guess (`Tore.Pantry.Lasts`).
  """
  @spec list_inventory(Scope.t()) :: [PantryItem.t()]
  def list_inventory(%Scope{} = scope) do
    from(p in PantryItem,
      left_join: i in Ingredient,
      on: i.id == p.ingredient_id,
      left_join: b in Tore.Basics.Basic,
      on:
        b.ingredient_id == p.ingredient_id and b.household_id == p.household_id and not b.stopped,
      order_by: [p.name, p.added_at, p.id],
      select: {p, b.interval_days, i.lasts_days, i.lasts}
    )
    |> Repo.all(Scope.repo_opts(scope))
    |> Enum.map(fn {item, rhythm, seen, lasts} ->
      %{item | half_life_days: rhythm || seen || Tore.Pantry.Lasts.half_life_days(lasts)}
    end)
  end

  @doc """
  Resolve a free-text name to one thing in the pantry by case-insensitive
  bidirectional substring match. Returns its rows (one per package) if exactly
  one thing matches, otherwise `{:ambiguous, candidates}`, a row of each, or
  `{:error, :not_found}`.

  Used by the agent's tool path so "we're out of milk" can find the
  pantry rows without the agent needing to know item ids.
  """
  @spec find_by_name_fuzzy(Scope.t(), String.t()) ::
          {:ok, [PantryItem.t()]} | {:ambiguous, [PantryItem.t()]} | {:error, :not_found}
  def find_by_name_fuzzy(%Scope{} = scope, query) when is_binary(query) do
    needle = String.downcase(String.trim(query))

    if needle == "" do
      {:error, :not_found}
    else
      matches =
        list_inventory(scope)
        |> Enum.filter(fn item ->
          name = String.downcase(item.name)
          String.contains?(name, needle) or String.contains?(needle, name)
        end)

      case Enum.uniq_by(matches, & &1.name) do
        [] -> {:error, :not_found}
        [_one] -> {:ok, matches}
        many -> {:ambiguous, many}
      end
    end
  end

  # Confidence order: most-certain bucket first, missing items last.
  # docs/specs/ui.md §16.5 — pantry rows render as belief, not category.
  @belief_order ~w[confirmed probable uncertain missing]a

  @spec list_inventory_by_belief(Scope.t()) :: [{atom(), [PantryItem.t()]}]
  def list_inventory_by_belief(%Scope{} = scope) do
    now = DateTime.utc_now()
    today = Tore.Clock.today()
    items = list_inventory(scope)
    grouped = Enum.group_by(items, &PantryItem.effective_belief(&1, now, today))

    @belief_order
    |> Enum.flat_map(fn key ->
      case Map.get(grouped, key) do
        nil -> []
        bucket -> [{key, bucket}]
      end
    end)
  end
end
