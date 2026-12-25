defmodule ToreWeb.IconsTest do
  use ExUnit.Case, async: true

  # The icons are a part of Phosphor, copied into the project. One that isn't there shows as nothing.
  test "every icon a page asks for is in the project" do
    files =
      for path <- Path.wildcard("assets/vendor/phosphor/*/*.svg"),
          into: MapSet.new(),
          do: Path.basename(path, ".svg")

    asked =
      for path <- Path.wildcard("lib/**/*.ex"),
          [_, icon] <- Regex.scan(~r/"ph-([a-z-]*[a-z])[" ]/, File.read!(path)),
          uniq: true,
          do: icon

    assert length(asked) > 40
    assert Enum.reject(asked, &(&1 in files)) == []
  end
end
