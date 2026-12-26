defmodule Tore.PictureBank do
  @moduledoc """
  The pictures the AI has drawn, shared by every household: a thing is drawn once, for whoever
  needs it first, and then it's there for all of them. A *food* is a thing as it's kept, for
  shelves and lists, beside the ones that came with the app (`Tore.Pantry.Icons`). A *piece* is
  what lies in the pan or on the plate, such as a slice of it: those that came with the app are
  read from the kitchen's own script, and every dish drawn since has left its new ones here.

  A row is a picture and a plain name for it, never whose it was. The first of a name stays, so
  nobody's picture changes under them.
  """

  import Ecto.Query

  alias Tore.{Agent, Household, Pi, Repo, Scope, Streams}
  alias Tore.Pantry.Icons
  alias Tore.PictureBank.Picture
  alias Tore.Recipes.{Drawing, Ingredient, Moves}

  @library Path.expand("../../assets/js/kitchen/library.js", __DIR__)
  @external_resource @library

  # The pieces that came with the app, by name: the first drawing of each, as the kitchen reads them.
  @pieces ~r/'(<svg .*?<\/svg>)'/
          |> Regex.scan(File.read!(@library), capture: :all_but_first)
          |> Enum.flat_map(fn [svg] -> Drawing.parts(svg) end)
          |> Enum.reverse()
          |> Map.new()

  @name ~r/\A[a-z][a-z_]{1,30}\z/

  # ── Foods ─────────────────────────────────────────────────────────────────

  @doc "What each food drawn since stands for, by name."
  @spec foods() :: %{String.t() => String.t()}
  def foods, do: Map.new(Repo.all(from p in drawn_foods(), select: {p.name, p.stands_for}))

  @doc "A food's picture, or nil."
  @spec food(String.t()) :: String.t() | nil
  def food(name), do: Repo.one(from p in drawn_foods(), where: p.name == ^name, select: p.svg)

  @doc "Of `names`, the foods drawn since the app's own, each with the piece it becomes when cut (its markup, or nil)."
  @spec cuts([String.t()]) :: %{String.t() => String.t() | nil}
  def cuts(names) do
    names = Enum.reject(names, &(&1 in Icons.stove()))

    foods =
      if names == [],
        do: [],
        else:
          Repo.all(from p in drawn_foods(), where: p.name in ^names, select: {p.name, p.piece})

    Map.new(foods, fn {name, piece} -> {name, piece && piece(piece)} end)
  end

  @doc """
  Puts a food in the bank: its `name`, what it `stands_for` (as `Icons.criteria/0` has it), and its
  `svg`, whose `<defs>` may hold the one piece it becomes when cut. The household's ingredients
  called one of `shown_on` get it at once; other households' that had no fitting picture are asked
  about again, with this one there. Answers which of the household's it's on.
  """
  @spec add_food(Scope.t(), map()) :: {:ok, [String.t()]} | {:error, String.t()}
  def add_food(%Scope{} = scope, %{name: name, stands_for: stands_for, svg: svg} = food) do
    with nil <- wrong_name(name), {:ok, svg} <- Drawing.validate_food(svg) do
      piece = List.first(Drawing.parts(svg))
      if piece, do: keep([piece])

      Repo.insert!(%Picture{
        kind: :food,
        name: name,
        stands_for: stands_for,
        piece: piece && elem(piece, 0),
        svg: svg
      })

      shown_on = show(scope, name, Map.get(food, :shown_on, []))
      ask_again(scope)
      :ok = Tore.Pantry.changed(scope)
      {:ok, shown_on}
    else
      {:error, _reason} = error -> error
      reason -> {:error, reason}
    end
  end

  defp wrong_name(name) do
    cond do
      not Regex.match?(@name, name) or name == Icons.none() ->
        "the name must be plain English in small letters and underscores, like dish_soap"

      name in Moves.gear() ->
        "#{name} is something to cook in, so a food can't have that name"

      Icons.known?(name) ->
        "there's already a picture called #{name}: use that one"

      true ->
        nil
    end
  end

  defp show(scope, picture, names) do
    keys = Enum.map(names, &Ingredient.to_key/1)
    called = from(i in Ingredient, where: i.key in ^keys)
    opts = Scope.repo_opts(scope)

    Repo.update_all(called, [set: [icon: picture]], opts)
    Repo.all(from(i in called, order_by: i.name, select: i.name), opts)
  end

  defp ask_again(scope) do
    none = from(i in Ingredient, where: i.icon == ^Icons.none())

    for id <- Household.list_ids(), id != scope.household_id do
      Repo.update_all(none, [set: [icon: nil]], id |> Scope.for_household() |> Scope.repo_opts())
    end
  end

  defp drawn_foods, do: from(p in Picture, where: p.kind == :food)

  # ── What nobody has drawn yet ─────────────────────────────────────────────

  @most_at_once 12

  @doc """
  The household's ingredients that no picture fits, by name: Jev looked, and there was none, and
  their words still ask for none.
  """
  @spec undrawn(Scope.t()) :: [String.t()]
  def undrawn(%Scope{} = scope) do
    from(i in Ingredient, where: i.icon == ^Icons.none(), order_by: i.name, select: i.name)
    |> Repo.all(Scope.repo_opts(scope))
    |> Enum.reject(&Icons.guess/1)
  end

  @doc """
  Cron entry: has pi draw what a household keeps that nobody has drawn, with the `draw_foods` job,
  at most once a week in each household and a dozen at a time.
  """
  @spec draw_undrawn() :: :ok
  def draw_undrawn do
    week = Streams.monday(Tore.Clock.today())

    Household.each_scope(fn scope ->
      with [_ | _] = names <- undrawn(scope),
           :ok <- Pi.check(scope),
           false <- Agent.ran?(scope, "draw_foods", week) do
        names = names |> Enum.take(@most_at_once) |> Enum.join(", ")
        Agent.run(scope, "draw_foods", week, "Draw these: #{names}.")
      end
    end)
  end

  # ── Pieces ────────────────────────────────────────────────────────────────

  @doc "Every piece there is, by name."
  @spec pieces() :: [String.t()]
  def pieces do
    drawn = Repo.all(from p in Picture, where: p.kind == :piece, select: p.name)
    Enum.sort(Map.keys(@pieces) ++ drawn)
  end

  @doc "A piece's markup, or nil."
  @spec piece(String.t()) :: String.t() | nil
  def piece(name) do
    @pieces[name] ||
      Repo.one(from p in Picture, where: p.kind == :piece and p.name == ^name, select: p.svg)
  end

  @doc "A dish's drawing with every piece it uses in it: those it doesn't define come from the bank."
  @spec fill(String.t()) :: String.t()
  def fill(svg), do: Drawing.fill(svg, &piece/1)

  @doc "Keeps the pieces a dish was drawn with that the bank hasn't."
  @spec keep_pieces(String.t()) :: :ok
  def keep_pieces(svg), do: svg |> Drawing.parts() |> keep()

  defp keep(parts) do
    now = DateTime.utc_now(:second)

    rows =
      for {name, svg} <- parts, not is_map_key(@pieces, name) do
        %{kind: :piece, name: name, svg: svg, inserted_at: now, updated_at: now}
      end

    Repo.insert_all(Picture, rows, on_conflict: :nothing)
    :ok
  end
end
