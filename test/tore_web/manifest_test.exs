defmodule ToreWeb.ManifestTest do
  use ToreWeb.ConnCase, async: true

  test "the app manifest offers Tore in the share sheet, opening Recipes with the link", %{
    conn: conn
  } do
    conn = get(conn, "/manifest.webmanifest")

    assert conn.status == 200
    manifest = Jason.decode!(conn.resp_body)

    assert %{
             "action" => "/recipes",
             "method" => "GET",
             "params" => %{"url" => "url", "text" => "text"}
           } =
             manifest["share_target"]
  end

  test "every icon the manifest and the pages name is there", %{conn: conn} do
    manifest = conn |> get("/manifest.webmanifest") |> Map.get(:resp_body) |> Jason.decode!()
    page = conn |> get("/login") |> html_response(200) |> LazyHTML.from_document()

    icons =
      Enum.map(manifest["icons"], & &1["src"]) ++
        LazyHTML.attribute(LazyHTML.query(page, ~s(link[rel*="icon"])), "href")

    assert "/icon-maskable-512.png" in icons and "/apple-touch-icon.png" in icons
    for icon <- icons, do: assert(get(conn, icon).status == 200, "no #{icon}")
  end
end
