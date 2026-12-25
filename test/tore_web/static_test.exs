defmodule ToreWeb.StaticTest do
  use ToreWeb.ConnCase, async: true

  # A page has some hundred pictures of food: they're kept for a day, and shown while a newer one is
  # fetched.
  test "a file with a plain name is kept for a day, one with its version for good", %{conn: conn} do
    [plain] = conn |> get("/favicon.ico") |> get_resp_header("cache-control")
    assert plain == "public, max-age=86400, stale-while-revalidate=2592000"

    [versioned] = conn |> get("/favicon.ico?vsn=d") |> get_resp_header("cache-control")
    assert versioned =~ "immutable"
  end
end
