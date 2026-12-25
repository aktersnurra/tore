defmodule ToreWeb.Dates do
  @moduledoc "Dates as the screens write them, in the household's language."

  use Gettext, backend: ToreWeb.Gettext

  @doc "The weekday written out: \"Wednesday\"."
  @spec weekday(Date.t()) :: String.t()
  def weekday(%Date{} = date) do
    case Date.day_of_week(date) do
      1 -> gettext("Monday")
      2 -> gettext("Tuesday")
      3 -> gettext("Wednesday")
      4 -> gettext("Thursday")
      5 -> gettext("Friday")
      6 -> gettext("Saturday")
      7 -> gettext("Sunday")
    end
  end

  @doc "The weekday mid-sentence: \"Wednesday\", but \"onsdag\" in Swedish."
  @spec weekday_in_sentence(Date.t()) :: String.t()
  def weekday_in_sentence(%Date{} = date) do
    if Gettext.get_locale(ToreWeb.Gettext) == "sv",
      do: String.downcase(weekday(date)),
      else: weekday(date)
  end

  @doc "The weekday as an owner, before a noun: \"Wednesday's\" (\"onsdagens\")."
  @spec weekday_possessive(Date.t()) :: String.t()
  def weekday_possessive(%Date{} = date) do
    case Date.day_of_week(date) do
      1 -> gettext("Monday's")
      2 -> gettext("Tuesday's")
      3 -> gettext("Wednesday's")
      4 -> gettext("Thursday's")
      5 -> gettext("Friday's")
      6 -> gettext("Saturday's")
      7 -> gettext("Sunday's")
    end
  end

  @doc "\"Wednesday 11 November\"."
  @spec long(Date.t()) :: String.t()
  def long(%Date{} = date), do: "#{weekday(date)} #{date.day} #{month(date)}"

  @doc "\"3 November\"."
  @spec day(Date.t()) :: String.t()
  def day(%Date{} = date), do: "#{date.day} #{month(date)}"

  @doc "The same where there's only room for a tag: \"3/11\"."
  @spec short(Date.t()) :: String.t()
  def short(%Date{} = date), do: "#{date.day}/#{date.month}"

  @doc "A week as \"9–15 November\", or \"30 November – 6 December\" across two months."
  @spec range(Date.t(), Date.t()) :: String.t()
  def range(%Date{month: m} = from, %Date{month: m} = to),
    do: "#{from.day}–#{to.day} #{month(to)}"

  def range(%Date{} = from, %Date{} = to),
    do: "#{from.day} #{month(from)} – #{to.day} #{month(to)}"

  @doc "A heading's month: \"November 2026\", capitalised in every language."
  @spec month_year(Date.t()) :: String.t()
  def month_year(%Date{} = date), do: "#{String.capitalize(month(date))} #{date.year}"

  @doc "How long something takes: \"20 min\", \"5 h\", \"1 h 35 min\"."
  @spec duration(non_neg_integer()) :: String.t()
  def duration(minutes) when minutes < 60, do: "#{minutes} min"
  def duration(minutes) when rem(minutes, 60) == 0, do: "#{div(minutes, 60)} h"
  def duration(minutes), do: "#{div(minutes, 60)} h #{rem(minutes, 60)} min"

  @doc "The month's name, as the locale writes it in a sentence: \"december\"."
  @spec month(Date.t()) :: String.t()
  def month(%Date{month: month}) do
    case month do
      1 -> gettext("January")
      2 -> gettext("February")
      3 -> gettext("March")
      4 -> gettext("April")
      5 -> gettext("May")
      6 -> gettext("June")
      7 -> gettext("July")
      8 -> gettext("August")
      9 -> gettext("September")
      10 -> gettext("October")
      11 -> gettext("November")
      12 -> gettext("December")
    end
  end
end
