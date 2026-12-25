defmodule Tore.Recipes.DrawingTest do
  use ExUnit.Case, async: true

  alias Tore.Recipes.Drawing

  @pea ~s|<g id="pea" data-heat="#93b85a . -"><circle r="4.6" fill="#3f8a2c"/></g>|
  @layers ~s|<circle r="70" fill="#ffe9a6"/><use href="#pea"/><use href="#pea" transform="translate(12 -8)"/>|

  defp svg(inside, attrs \\ ~s|viewBox="-100 -100 200 200"|),
    do: ~s|<svg xmlns="http://www.w3.org/2000/svg" #{attrs}>#{inside}</svg>|

  # A drawing with `extra` among its layers.
  defp with_extra(extra), do: svg("<defs>#{@pea}</defs>#{@layers}#{extra}")

  defp refused(svg) do
    assert {:error, reason} = Drawing.validate(svg)
    reason
  end

  test "a drawing of its own parts is kept as pi wrote it, trimmed" do
    drawing = with_extra(~s|<path d="M0 0C1 1 2 2 3 3Z" fill="none" stroke="#FFF" opacity=".2"/>|)
    assert Drawing.validate("\n  #{drawing}\n") == {:ok, drawing}
  end

  test "one <svg> and nothing else" do
    drawing = with_extra("")

    assert refused("") =~ "one <svg"
    assert refused("Here it is: " <> drawing) =~ "one <svg"
    assert refused("```svg\n#{drawing}\n```") =~ "one <svg"
    assert refused(drawing <> drawing) =~ "not several"
    assert refused(with_extra(drawing)) =~ "<svg> can't be used inside"
    assert refused(~s|<?xml version="1.0"?>| <> drawing) =~ "one <svg"
    assert refused(with_extra("<!-- the peas -->")) =~ "comments"
    assert refused(with_extra("<![CDATA[x]]>")) =~ "CDATA"
  end

  test "well-formed, in SVG's namespace, on the plate the app draws" do
    assert refused(with_extra("<g><circle r=\"1\"/>")) =~ "not well-formed XML, line 1"
    assert refused(with_extra("&nbsp;")) =~ "not well-formed XML"

    assert refused(~s|<svg viewBox="-100 -100 200 200">#{@layers}</svg>|) =~ "xmlns"
    assert refused(svg(@layers, "")) =~ "viewBox"
    assert refused(svg(@layers, ~s|viewBox="0 0 200 200"|)) =~ "viewBox"
  end

  test "at most 40 000 bytes" do
    assert refused(with_extra(String.duplicate(" ", 40_000))) =~ "the most is 40000"
  end

  test "only shapes: nothing that runs, loads or styles" do
    for name <- ~w(script image text style foreignObject linearGradient a),
        do: assert(refused(with_extra("<#{name}/>")) =~ "<#{name}> can't be used")

    assert refused(with_extra(~s|<g onclick="x()"/>|)) =~ "no onclick"
    assert refused(svg(@layers, ~s|viewBox="-100 -100 200 200" onload="x()"|)) =~ "no onload"
    assert refused(with_extra(~s|<g style="fill:red"/>|)) =~ "no style"
    assert refused(with_extra(~s|<g clip-path="URL(#pea)"/>|)) =~ "no url("
    assert refused(with_extra(~s|<g mask="&#117;rl(#pea)"/>|)) =~ "no url("
  end

  test "colours are hex or none, since the stove reads no others" do
    for colour <- ["red", "url(#pea)", "rgb(1,2,3)"],
        do: assert(refused(with_extra(~s|<g fill="#{colour}"/>|)) =~ "must be a colour")
  end

  test "every part used is defined in the drawing" do
    assert refused(with_extra(~s|<use href="#shrimp"/>|)) =~ "#shrimp is used but not defined"

    assert refused(with_extra(~s|<use href="https://x.se/a.svg#pea"/>|)) =~
             "a part of this drawing"

    assert refused(with_extra(~s|<g id="Lemon_Wedge"/>|)) =~ "like lemon-wedge"

    xlink = ~s|<use xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="//x.se/a"/>|
    assert refused(with_extra(xlink)) =~ "a part of this drawing"
  end

  test "at least three layers, not counting the parts" do
    assert refused(svg(~s|<defs>#{@pea}</defs><g><use href="#pea"/><use href="#pea"/></g>|)) =~
             "at least 3 layers"
  end

  test "a food's own picture has its own size, and needs fewer layers" do
    layers = ~s|<circle r="40" fill="#e23b22"/><circle r="9" fill="#fff"/>|
    food = svg(layers, ~s|viewBox="-50 -50 100 100"|)

    assert Drawing.validate_food(food) == {:ok, food}
    assert {:error, reason} = Drawing.validate_food(svg(layers))
    assert reason =~ "viewBox=\"-50 -50 100 100\""

    assert {:error, "the drawing is " <> _} =
             Drawing.validate_food(food <> String.duplicate(" ", 12_000) <> "x")
  end

  test "its parts can be taken out, each as it's written" do
    lemon = ~s|<g id="lemon"><g opacity=".5"><path d="M0 0L1 1Z"/></g><use href="#pea"/></g>|
    drawing = svg("<defs>#{@pea}\n#{lemon}</defs>#{@layers}<g id=\"not-a-part\"/>")

    assert Drawing.parts(drawing) == [{"pea", @pea}, {"lemon", lemon}]
    assert Drawing.parts(svg(@layers)) == []
    # What the parser read as text is written as text again.
    assert [{"a", ~s|<g id="a" class="&lt;&quot;"/>|}] =
             Drawing.parts(svg(~s|<defs><g id="a" class='&lt;"'/></defs>|))
  end

  test "what a drawing uses and doesn't have is put in, with what that uses" do
    pod = ~s|<g id="pod"><use href="#pea"/></g>|
    find = &Map.get(%{"pod" => pod, "pea" => @pea}, &1)

    drawing = svg(@layers <> ~s|<use href="#pod"/>|)
    assert {:ok, filled} = drawing |> Drawing.fill(find) |> Drawing.validate()
    assert Enum.sort(Drawing.parts(filled)) == [{"pea", @pea}, {"pod", pod}]

    # Its own is kept, and what nobody has is for `validate/1` to say.
    own = svg("<defs>#{@pea}</defs>#{@layers}")
    assert Drawing.fill(own, fn _ -> flunk("asked for a part it has") end) == own
    assert drawing |> Drawing.fill(fn _ -> nil end) |> refused() =~ "#pea is used but not defined"
    assert Drawing.fill("<!DOCTYPE svg><svg></svg>", find) == "<!DOCTYPE svg><svg></svg>"
  end
end
