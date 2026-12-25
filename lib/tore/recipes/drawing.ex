defmodule Tore.Recipes.Drawing do
  @moduledoc """
  A recipe's dish seen from above, as SVG that pi writes by hand (`draw_dish`, kept in the recipe's
  `drawing`). Screens show it as an image, and the stove takes it apart for its pieces
  (`assets/js/kitchen/draw.js`), so it holds everything it uses and is nothing but shapes: a part
  it uses without drawing it is put in from the picture bank (`Tore.PictureBank`) first. What
  the stove would skip without a word, such as a colour by name, is refused here instead. How pi
  draws is in `harness/tasks/finish_recipe.md`.
  """

  @namespace "http://www.w3.org/2000/svg"
  @dish %{view_box: "-100 -100 200 200", middle: "the plate", max_bytes: 40_000, min_layers: 3}
  @food %{view_box: "-50 -50 100 100", middle: "the picture", max_bytes: 12_000, min_layers: 2}
  @shapes ~w(defs g path circle ellipse rect use)

  @typep element :: {depth :: non_neg_integer(), name :: String.t(), attrs :: [attr()]}
  @typep attr :: {name :: String.t(), value :: String.t()}

  @doc "Checks a drawing as pi sends it: the SVG, trimmed, or what is wrong, for pi to fix."
  @spec validate(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def validate(svg) when is_binary(svg), do: validate(svg, @dish)

  @doc "The same for one food on its own, as the picture bank keeps it (`Tore.PictureBank`)."
  @spec validate_food(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def validate_food(svg) when is_binary(svg), do: validate(svg, @food)

  defp validate(svg, format) do
    svg = String.trim(svg)

    with nil <- wrong_text(svg, format),
         {:ok, elements} <- parse(svg),
         nil <- wrong_drawing(elements, format) do
      {:ok, svg}
    else
      {:error, _reason} = error -> error
      reason -> {:error, reason}
    end
  end

  @doc "The parts a drawing defines, in order: each one's name and its `<g>`."
  @spec parts(String.t()) :: [{name :: String.t(), markup :: String.t()}]
  def parts(svg) do
    {:ok, elements} = parse(svg)

    for {{1, "defs", _attrs}, inside} <- nested(tl(elements)),
        {{_depth, _name, attrs}, _inside} = part <- nested(inside),
        {"id", id} <- attrs,
        do: {id, markup(part)}
  end

  @doc """
  Defines the parts a drawing uses and doesn't have, each as `find` knows it by name, and what
  those use in turn. What `find` doesn't know is left for `validate/1` to refuse.
  """
  @spec fill(String.t(), (String.t() -> String.t() | nil)) :: String.t()
  def fill(svg, find) do
    svg = String.trim(svg)

    with nil <- wrong_text(svg, @dish),
         {:ok, elements} <- parse(svg),
         [_ | _] = found <- elements |> undefined() |> Enum.map(find) |> Enum.filter(& &1) do
      ~r/\A<svg\b[^>]*>/
      |> Regex.replace(svg, fn root -> "#{root}<defs>#{found}</defs>" end)
      |> fill(find)
    else
      _ -> svg
    end
  end

  # Elements come in the order they're written, so what's inside one follows it, deeper.
  defp nested([]), do: []

  defp nested([{depth, _name, _attrs} = element | rest]) do
    {inside, rest} = Enum.split_while(rest, fn {deeper, _, _} -> deeper > depth end)
    [{element, inside} | nested(rest)]
  end

  defp markup({{_depth, name, attrs}, inside}) do
    attrs = for {name, value} <- attrs, do: ~s( #{name}="#{Plug.HTML.html_escape(value)}")

    case Enum.map_join(nested(inside), &markup/1) do
      "" -> "<#{name}#{attrs}/>"
      inside -> "<#{name}#{attrs}>#{inside}</#{name}>"
    end
  end

  defp wrong_text(svg, format) do
    cond do
      byte_size(svg) > format.max_bytes ->
        "the drawing is #{byte_size(svg)} bytes; the most is #{format.max_bytes}"

      not Regex.match?(~r/\A<svg\s.*<\/svg>\z/s, svg) ->
        "send one <svg ...>...</svg> and nothing around it"

      String.contains?(svg, ["<!", "<?"]) ->
        "leave out comments, CDATA, <!DOCTYPE> and <?xml?>"

      true ->
        nil
    end
  end

  @spec parse(String.t()) :: {:ok, [element()]} | {:error, String.t()}
  defp parse(svg) do
    case :xmerl_sax_parser.stream(svg, event_fun: &event/3, event_state: {0, []}) do
      {:ok, {_depth, elements}, ""} ->
        {:ok, Enum.reverse(elements)}

      {:ok, _state, _rest} ->
        {:error, "send one <svg>, not several"}

      {_tag, {_, _, line}, reason, _open, _state} ->
        {:error, "not well-formed XML, line #{line}: #{reason}"}
    end
  end

  defp event({:startElement, uri, name, _qualified, attrs}, _location, {depth, elements}) do
    attrs = for {_uri, _prefix, name, value} <- attrs, do: {to_string(name), to_string(value)}
    # The parser gives the namespace apart from the attributes; only the <svg>'s own matters.
    attrs = if depth == 0, do: [{"xmlns", to_string(uri)} | attrs], else: attrs
    {depth + 1, [{depth, to_string(name), attrs} | elements]}
  end

  defp event({:endElement, _uri, _name, _qualified}, _location, {depth, elements}),
    do: {depth - 1, elements}

  defp event(_event, _location, state), do: state

  defp wrong_drawing([{0, _svg, root} | inside] = elements, format) do
    attrs = Enum.flat_map(inside, fn {_depth, _name, attrs} -> attrs end)

    cond do
      {"xmlns", @namespace} not in root ->
        "the <svg> needs xmlns=\"#{@namespace}\""

      {"viewBox", format.view_box} not in root ->
        "the <svg> needs viewBox=\"#{format.view_box}\", with the middle of #{format.middle} at 0 0"

      unknown = Enum.find(inside, fn {_depth, name, _attrs} -> name not in @shapes end) ->
        "<#{elem(unknown, 1)}> can't be used inside the <svg>, only #{Enum.join(@shapes, ", ")}"

      reason = Enum.find_value(root ++ attrs, &wrong_attr/1) ->
        reason

      missing = List.first(undefined(elements)) ->
        "##{missing} is used but not defined, and the picture bank has no such piece: define it in \
        this drawing's own <defs>"

      Enum.count(inside, fn {depth, name, _attrs} -> depth == 1 and name != "defs" end) <
          format.min_layers ->
        "draw at least #{format.min_layers} layers straight in the <svg>, after <defs>"

      true ->
        nil
    end
  end

  # The parts used and not defined, by name.
  defp undefined(elements) do
    attrs = Enum.flat_map(elements, fn {_depth, _name, attrs} -> attrs end)
    ids = for {"id", id} <- attrs, do: id
    Enum.uniq(for {"href", "#" <> id} <- attrs, id not in ids, do: id)
  end

  defp wrong_attr({"style", _value}), do: "no style attributes: use fill, stroke and opacity"
  defp wrong_attr({"on" <> _ = name, _value}), do: "no #{name} attribute: a drawing runs nothing"

  defp wrong_attr({"id", id}) do
    if not Regex.match?(~r/\A[a-z][a-z0-9-]{0,30}\z/, id),
      do:
        "id #{inspect(id)} must be small letters, digits and hyphens, at most 31, like lemon-wedge"
  end

  defp wrong_attr({"href", href}) do
    if not String.starts_with?(href, "#"),
      do: "href #{inspect(href)} must be a part of this drawing, like #lemon-wedge"
  end

  defp wrong_attr({name, colour}) when name in ~w(fill stroke) do
    if not Regex.match?(~r/\A(#[0-9a-f]{3,8}|none)\z/i, colour),
      do: "#{name} #{inspect(colour)} must be a colour like #e23b22, or none"
  end

  defp wrong_attr({name, value}) do
    if value =~ ~r/url\(/i, do: "no url( in #{name}"
  end
end
