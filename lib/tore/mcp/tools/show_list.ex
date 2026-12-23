defmodule Tore.Mcp.Tools.ShowList do
  @moduledoc """
  Shows this week's shopping list as a card: what's left, by section, in the order the household
  walks its store. The card ticks with `tick_item` and `untick_item`, and calls this again to read
  the list as it stands.
  """
  @behaviour Tore.Mcp.Tool
  use Gettext, backend: ToreWeb.Gettext

  alias Tore.{Shop, Streams}
  alias Tore.Mcp.Cards

  @impl true
  def name, do: "show_list"

  @impl true
  def description,
    do: """
    Shows this week's shopping list to the person as a card they tick things off on. Use it when \
    they want to see the list or are going shopping. The result is drawn for them, so don't repeat \
    it in text. To only know what's on the list, read get_context. If the card is already open and \
    you change the list, call the card's own refresh_list, when you're offered it, instead of \
    showing it again.\
    """

  @impl true
  def schema, do: %{"type" => "object", "properties" => %{}, "additionalProperties" => false}

  @impl true
  def card,
    do: %{
      "title" => gettext("Shopping list"),
      "annotations" => %{"readOnlyHint" => true},
      "_meta" => %{
        "ui" => %{"resourceUri" => Cards.uri("list")},
        # Lets someone open the list from Claude's Artifacts page, without asking for it.
        "openai/ui" => %{"entrypoints" => [%{"type" => "global"}]}
      }
    }

  @impl true
  def call(scope, _args) do
    list_id = Streams.shop_list(scope, Streams.monday(Tore.Clock.today()))
    {:ok, state} = Shop.load_list(scope, list_id)
    left = state.items |> Map.values() |> Enum.reject(& &1.checked)

    {:ok,
     %{
       left: length(left),
       sections:
         for {section, items} <- Shop.by_section(left, Shop.Walk.order(scope)) do
           %{
             label: ToreWeb.Look.section_label(section),
             items: for(i <- items, do: %{id: i.id, name: i.name, amount: Shop.amount_label(i)})
           }
         end,
       url: ToreWeb.Endpoint.url() <> "/shop",
       lang: Tore.Household.locale(scope) || "sv",
       words: words()
     }}
  end

  # The card's own words, in the household's language.
  defp words,
    do: %{
      title: gettext("Shopping list"),
      left: gettext("left to buy"),
      empty: gettext("Nothing left to buy"),
      full_screen: gettext("Full screen"),
      open: gettext("Open in Tore"),
      failed: gettext("Tore didn't get that. Try again.")
    }
end
