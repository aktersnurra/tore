defmodule ToreWeb.RecipeImageController do
  use ToreWeb, :controller

  alias Tore.ImageResize
  alias Tore.Recipes
  alias Tore.Recipes.Pictures
  alias ToreWeb.RecipeImage

  # A signed URL, or a versioned one, names one picture forever (see `ToreWeb.RecipeImage`): keep
  # it a year and never ask again. An unversioned or stale one is checked each time, which the
  # ETag answers with a 304 without touching storage. The original sent in place of a width is never kept as
  # that width for long: five minutes while the width is still being made, an hour when it can't
  # be (no vips, not a photo), so it's picked up once it can.
  @forever "private, max-age=31536000, immutable"
  @revalidate "private, no-cache"
  @pending "private, max-age=300"
  @for_now "private, max-age=3600"

  @doc """
  A picture by its signed link: no session and no database, only the signature checked and the
  picture read. An unsigned or tampered link is a 404.
  """
  def signed(conn, %{"signature" => signature, "key" => encoded_key} = params) do
    case RecipeImage.verify(signature, encoded_key) do
      {:ok, key} -> serve(conn, key, Pictures.width(params["w"]), true)
      :error -> send_resp(conn, 404, "")
    end
  end

  @doc "A picture by its recipe, behind login: for what only knows a recipe's id."
  def show(conn, %{"id" => id} = params) do
    width = Pictures.width(params["w"])

    case Recipes.image_path!(conn.assigns.current_scope, id) do
      key when is_binary(key) -> serve(conn, key, width, params["v"] == RecipeImage.version(key))
      nil -> send_resp(conn, 404, "")
    end
  end

  @doc """
  A recipe's drawing (`Tore.Recipes.Drawing`), behind login. A model wrote the SVG, so it's sent
  to be looked at only: opened on its own it can run and load nothing.
  """
  def drawing(conn, %{"id" => id} = params) do
    case Recipes.get!(conn.assigns.current_scope, id).drawing do
      svg when is_binary(svg) ->
        current? = params["v"] == RecipeImage.version(svg)

        send_drawing(conn, svg, if(current?, do: @forever, else: @revalidate))

      nil ->
        send_resp(conn, 404, "")
    end
  end

  @doc "What the dishes nobody has drawn yet are sketched from (`Tore.Kitchen.undrawn/1`)."
  def undrawn(conn, _params), do: json(conn, Tore.Kitchen.undrawn(conn.assigns.current_scope))

  @doc "A food's picture from the bank (`Tore.PictureBank`), sent as a drawing is. One never changes."
  def food(conn, %{"file" => file}) do
    case file |> String.trim_trailing(".svg") |> Tore.PictureBank.food() do
      svg when is_binary(svg) -> send_drawing(conn, svg, @forever)
      nil -> send_resp(conn, 404, "")
    end
  end

  defp send_drawing(conn, svg, cache_control) do
    conn
    |> put_resp_header("cache-control", cache_control)
    |> put_resp_header("x-content-type-options", "nosniff")
    |> put_resp_header("content-security-policy", "default-src 'none'; sandbox")
    |> put_resp_content_type("image/svg+xml")
    |> send_resp(200, svg)
  end

  defp serve(conn, key, width, current?) do
    etag = ~s("#{RecipeImage.version(key)}#{width && "-#{width}"}")

    conn =
      conn
      |> put_resp_header("etag", etag)
      |> put_resp_header("cache-control", if(current?, do: @forever, else: @revalidate))
      |> put_resp_header("x-content-type-options", "nosniff")

    if etag in if_none_match(conn) do
      send_resp(conn, 304, "")
    else
      send_image(conn, key, width, current?)
    end
  end

  defp send_image(conn, key, width, current?) do
    case Pictures.get(key, width) do
      {:ok, body, how} ->
        conn
        |> fallback_caching(width, how, current?)
        |> put_resp_content_type(body |> ImageResize.format() |> ImageResize.content_type(), nil)
        |> send_resp(200, body)

      _ ->
        conn
        |> delete_resp_header("etag")
        |> delete_resp_header("cache-control")
        |> send_resp(404, "")
    end
  end

  # Asked for a width and got the original: don't let the browser keep it as that width.
  defp fallback_caching(conn, width, how, current?)
       when width != nil and how in [:pending, :original] do
    cache_control =
      cond do
        not current? -> @revalidate
        how == :pending -> @pending
        true -> @for_now
      end

    conn
    |> delete_resp_header("etag")
    |> put_resp_header("cache-control", cache_control)
  end

  defp fallback_caching(conn, _width, _how, _current?), do: conn

  defp if_none_match(conn) do
    conn
    |> get_req_header("if-none-match")
    |> Enum.flat_map(&String.split(&1, ","))
    |> Enum.map(&(&1 |> String.trim() |> String.trim_leading("W/")))
  end
end
