defmodule ToreWeb.Spending do
  @moduledoc """
  What the household spent on food this month, under the shopping list: the month's total
  against last month's, the latest receipts and eating out pegged to a string, and a receipt photo to scan. Shop owns
  the upload and the reading (`ToreWeb.ShopLive`); this only draws it.
  """

  use ToreWeb, :html

  alias Tore.Costs

  @recent_receipts 5

  @doc "This month's figures for the household, as `spending/1` takes them."
  @spec load(Tore.Scope.t()) :: map()
  def load(scope) do
    today = Tore.Clock.today()
    last_month = today |> Date.beginning_of_month() |> Date.add(-1)
    total = Costs.monthly_total(scope, today.year, today.month)
    last = Costs.monthly_total(scope, last_month.year, last_month.month)

    %{
      month_total: total,
      month_change: change(total, last),
      receipts: Costs.recent_receipts(scope, @recent_receipts),
      dining: Costs.eating_out_in_month(scope, today.year, today.month)
    }
  end

  defp change(total, last) do
    # Before anything is bought there's nothing to compare.
    if Decimal.gt?(last, 0) and Decimal.gt?(total, 0) do
      total
      |> Decimal.sub(last)
      |> Decimal.mult(100)
      |> Decimal.div(last)
      |> Decimal.round(0)
      |> Decimal.to_integer()
    end
  end

  attr :spending, :map, required: true
  attr :scanning, :boolean, required: true
  attr :upload, :any, required: true, doc: "the receipt photo upload"

  def spending(assigns) do
    ~H"""
    <section id="spending" class="string-wall is-spending">
      <div class="flex flex-wrap items-end justify-between gap-3">
        <div class="min-w-0">
          <h2 class="t-head">{gettext("Spent this month")}</h2>
          <p id="month-total" class="t-title num">
            {money(@spending.month_total)} kr
          </p>
          <p
            :if={@spending.month_change}
            class="on-wall num"
          >
            {gettext("%{change} compared with last month",
              change: signed_percent(@spending.month_change)
            )}
          </p>
        </div>
        <form id="receipt-photo-form" phx-change="validate_upload" class="shrink-0">
          <.live_file_input upload={@upload} class="hidden" />
          <label
            :if={!@scanning}
            for={@upload.ref}
            class="pill press cursor-pointer"
          >
            <.icon name="ph-camera" /> {gettext("Scan receipt")}
          </label>
          <span
            :if={@scanning}
            role="status"
            class="on-wall inline-flex h-11 items-center gap-2"
          >
            <.icon name="ph-arrows-clockwise" class="size-4 motion-safe:animate-spin" /> {gettext(
              "Reading the receipt…"
            )}
          </span>
        </form>
      </div>

      <ul :if={@spending.receipts != [] or @spending.dining != []} class="string">
        <.spent_row
          :for={{r, i} <- Enum.with_index(@spending.receipts)}
          at={i}
          title={r.store_name || gettext("Unknown store")}
          date={r.date}
          amount={r.total_amount}
          receipt={r}
        />
        <.spent_row
          :for={{d, i} <- Enum.with_index(@spending.dining, length(@spending.receipts))}
          at={i}
          title={d.place || gettext("Eating out")}
          date={d.date}
          amount={d.amount}
        />
      </ul>
      <p
        :if={@spending.receipts == [] and @spending.dining == []}
        class="on-wall mt-3"
      >
        {gettext("No receipts yet. Scan one after you shop.")}
      </p>
    </section>
    """
  end

  attr :at, :integer, required: true, doc: "its place on the string"
  attr :title, :string, required: true
  attr :date, Date, required: true
  attr :amount, :any, required: true

  attr :receipt, :any,
    default: nil,
    doc: "a receipt shows which week it counts towards, and a tap moves it to the other"

  defp spent_row(assigns) do
    ~H"""
    <li class="pegged" style={"--i: #{@at}"}>
      <span class="peg" aria-hidden="true"></span>
      <span>{Calendar.strftime(@date, "%-d/%-m")}</span>
      <b class="pegged-store">{@title}</b>
      <button
        :if={@receipt}
        id={"receipt-week-#{@receipt.id}-#{@receipt.week_start}"}
        type="button"
        phx-click="move_receipt_week"
        phx-value-id={@receipt.id}
        data-role="receipt-week"
        class="pegged-week settle press num"
        aria-label={
          gettext("Counts towards week %{week}. Tap to move it.",
            week: Tore.Streams.week_number(@receipt.week_start)
          )
        }
      >
        {gettext("Week %{week}", week: Tore.Streams.week_number(@receipt.week_start))}
        <.icon name="ph-arrows-left-right" class="size-3.5" />
      </button>
      <span :if={!@receipt} class="pegged-lines" aria-hidden="true"></span>
      <b :if={@amount} class="num">{money(@amount)} kr</b>
    </li>
    """
  end

  defp signed_percent(n) when n < 0, do: "−#{-n} %"
  defp signed_percent(n), do: "+#{n} %"

  defp money(%Decimal{} = amount), do: Tore.Money.format(amount)
end
