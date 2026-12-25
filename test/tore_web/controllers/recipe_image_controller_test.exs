defmodule ToreWeb.RecipeImageControllerTest do
  use ToreWeb.ConnCase, async: false
  import Ecto.Query, only: [from: 2]
  alias Tore.Recipes
  alias Tore.Storage.{Buckets, Mock}

  setup do
    Mock.reset()
    user = user_fixture(name: "Gustaf")
    # Insert directly via Repo — Recipes.create/1 spawns an async image-generation
    # Task that would race this test by populating image_path behind our backs.
    {:ok, recipe} =
      %Tore.Recipes.Recipe{
        household_id: home_scope().household_id,
        title: "Roast chicken",
        recipe_type: :meal
      }
      |> Tore.Repo.insert()

    %{user: user, recipe: recipe}
  end

  defp authed(conn, user), do: Plug.Test.init_test_session(conn, %{user_id: user.id})

  test "serves the image bytes for a recipe with an image", %{
    conn: conn,
    user: user,
    recipe: recipe
  } do
    key = "recipes/#{recipe.id}/abc.jpg"
    {:ok, _} = Mock.put_object(Buckets.recipes(), key, "the image bytes")
    {:ok, _} = set_image_path(recipe, key)

    conn = get(authed(conn, user), ~p"/images/recipes/#{recipe.id}")

    assert conn.status == 200
    assert get_resp_header(conn, "content-type") == ["image/jpeg"]
    assert conn.resp_body == "the image bytes"
  end

  test "returns 404 when the recipe has no image", %{conn: conn, user: user, recipe: recipe} do
    conn = get(authed(conn, user), ~p"/images/recipes/#{recipe.id}")
    assert conn.status == 404
  end

  test "returns 404 when the stored object is missing", %{
    conn: conn,
    user: user,
    recipe: recipe
  } do
    {:ok, _} = set_image_path(recipe, "recipes/#{recipe.id}/missing.jpg")
    conn = get(authed(conn, user), ~p"/images/recipes/#{recipe.id}")
    assert conn.status == 404
  end

  test "another household's recipe image is a 404", %{conn: conn, user: user} do
    {:ok, theirs} =
      %Tore.Recipes.Recipe{
        household_id: household_fixture().id,
        title: "Kåldolmar",
        recipe_type: :meal,
        image_path: "households/0/recipes/0/theirs.jpg"
      }
      |> Tore.Repo.insert()

    {:ok, _} = Mock.put_object(Buckets.recipes(), theirs.image_path, "their bytes")

    assert_error_sent 404, fn -> get(authed(conn, user), ~p"/images/recipes/#{theirs.id}") end
  end

  test "redirects unauthenticated requests to login", %{conn: conn, recipe: recipe} do
    conn = get(conn, ~p"/images/recipes/#{recipe.id}")
    assert redirected_to(conn) == "/login"
  end

  describe "caching" do
    setup %{recipe: recipe} do
      key = "recipes/#{recipe.id}/abc.jpg"
      {:ok, _} = Mock.put_object(Buckets.recipes(), key, "the image bytes")
      {:ok, recipe} = set_image_path(recipe, key)
      %{recipe: recipe, version: ToreWeb.RecipeImage.version(key)}
    end

    test "a signed URL is kept for a year", %{conn: conn, user: user, recipe: recipe} do
      conn = get(authed(conn, user), ToreWeb.RecipeImage.path(recipe))

      assert conn.status == 200
      assert get_resp_header(conn, "cache-control") == ["private, max-age=31536000, immutable"]
    end

    test "a versioned recipe URL is kept for a year", %{
      conn: conn,
      user: user,
      recipe: recipe,
      version: version
    } do
      conn = get(authed(conn, user), ~p"/images/recipes/#{recipe.id}?v=#{version}")

      assert conn.status == 200
      assert get_resp_header(conn, "cache-control") == ["private, max-age=31536000, immutable"]
    end

    test "an unversioned or stale URL is revalidated", %{conn: conn, user: user, recipe: recipe} do
      for path <- [~p"/images/recipes/#{recipe.id}", ~p"/images/recipes/#{recipe.id}?v=old"] do
        conn = get(authed(conn, user), path)
        assert conn.status == 200
        assert get_resp_header(conn, "cache-control") == ["private, no-cache"]
      end
    end

    test "a matching ETag is a 304 without reading storage", %{
      conn: conn,
      user: user,
      recipe: recipe,
      version: version
    } do
      Mock.reset()

      conn =
        conn
        |> authed(user)
        |> put_req_header("if-none-match", ~s(W/"#{version}"))
        |> get(~p"/images/recipes/#{recipe.id}")

      assert conn.status == 304
      assert conn.resp_body == ""
      assert get_resp_header(conn, "etag") == [~s("#{version}")]
    end

    test "a picture's URL is the same every time, and a new picture is a new URL", %{
      recipe: recipe
    } do
      before = ToreWeb.RecipeImage.path(recipe)
      assert before =~ ~r"\A/images/pictures/[\w-]+/[\w-]+\z"
      assert ToreWeb.RecipeImage.path(recipe) == before

      refute ToreWeb.RecipeImage.path(%{recipe | image_path: "recipes/#{recipe.id}/new.jpg"}) ==
               before

      assert ToreWeb.RecipeImage.path(%{recipe | image_path: nil}) == nil
    end

    test "a width is served small, as WebP, with its own ETag", %{
      conn: conn,
      user: user,
      recipe: recipe,
      version: version
    } do
      conn = get(authed(conn, user), ToreWeb.RecipeImage.path(recipe, 256))

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["image/webp"]
      assert conn.resp_body =~ "256:the image bytes"
      assert get_resp_header(conn, "etag") == [~s("#{version}-256")]
      assert get_resp_header(conn, "cache-control") == ["private, max-age=31536000, immutable"]
    end

    test "a width that can't be made is the original, kept an hour", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      {:ok, _} = Mock.put_object(Buckets.recipes(), recipe.image_path, "not an image")
      conn = get(authed(conn, user), ToreWeb.RecipeImage.path(recipe, 720))

      assert conn.status == 200
      assert conn.resp_body == "not an image"
      assert get_resp_header(conn, "cache-control") == ["private, max-age=3600"]
      assert get_resp_header(conn, "etag") == []
    end

    test "a width still being made is the original, kept five minutes", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      {:ok, _} = Mock.put_object(Buckets.recipes(), recipe.image_path, "slow bytes")
      conn = get(authed(conn, user), ToreWeb.RecipeImage.path(recipe, 1440))

      assert conn.status == 200
      assert conn.resp_body == "slow bytes"
      assert get_resp_header(conn, "cache-control") == ["private, max-age=300"]
      assert get_resp_header(conn, "etag") == []
    end

    test "a width Tore doesn't make is the original", %{conn: conn, user: user, recipe: recipe} do
      conn = get(authed(conn, user), ~p"/images/recipes/#{recipe.id}?w=999")
      assert conn.resp_body == "the image bytes"
    end

    test "says PNG when the bytes are PNG", %{conn: conn, user: user, recipe: recipe} do
      {:ok, _} =
        Mock.put_object(Buckets.recipes(), recipe.image_path, <<0x89, "PNG", 13, 10, 26, 10>>)

      conn = get(authed(conn, user), ~p"/images/recipes/#{recipe.id}")
      assert get_resp_header(conn, "content-type") == ["image/png"]
    end
  end

  describe "a signed link" do
    setup %{recipe: recipe} do
      key = "households/#{home_scope().household_id}/recipes/#{recipe.id}/abc.jpg"
      {:ok, _} = Mock.put_object(Buckets.recipes(), key, "the image bytes")
      {:ok, recipe} = set_image_path(recipe, key)
      %{recipe: recipe}
    end

    test "needs no login", %{conn: conn, recipe: recipe} do
      conn = get(conn, ToreWeb.RecipeImage.path(recipe, 720))

      assert conn.status == 200
      assert conn.resp_body =~ "720:the image bytes"
      assert get_resp_header(conn, "set-cookie") == []
    end

    test "doesn't read the database: it serves even once the recipe is gone", %{
      conn: conn,
      recipe: recipe
    } do
      path = ToreWeb.RecipeImage.path(recipe)
      Tore.Repo.delete!(recipe)

      assert get(conn, path).resp_body == "the image bytes"
    end

    test "a tampered signature, or another key under it, is a 404", %{conn: conn, recipe: recipe} do
      ["", "images", "pictures", signature, encoded] =
        String.split(ToreWeb.RecipeImage.path(recipe), "/")

      other = Base.url_encode64("households/0/recipes/0/theirs.jpg", padding: false)
      {:ok, _} = Mock.put_object(Buckets.recipes(), "households/0/recipes/0/theirs.jpg", "theirs")

      for path <- [
            "/images/pictures/#{String.reverse(signature)}/#{encoded}",
            "/images/pictures/#{signature}/#{other}",
            "/images/pictures/#{signature}/not*base64",
            "/images/pictures/x/#{encoded}"
          ] do
        assert get(conn, path).status == 404
      end
    end
  end

  defp set_image_path(recipe, key) do
    recipe
    |> Ecto.Changeset.change(image_path: key)
    |> Tore.Repo.update()
  end

  describe "a recipe's drawing" do
    @svg ~s(<svg xmlns="http://www.w3.org/2000/svg" viewBox="-100 -100 200 200"></svg>)

    test "is an SVG to look at only: opened on its own it can run nothing", %{
      conn: conn,
      user: user
    } do
      {:ok, recipe} = Tore.Recipes.create(home_scope(), %{title: "Gryta", drawing: @svg})
      conn = get(authed(conn, user), ToreWeb.RecipeImage.drawing(recipe))

      assert response(conn, 200) == @svg
      assert ["image/svg+xml" <> _] = get_resp_header(conn, "content-type")
      assert get_resp_header(conn, "content-security-policy") == ["default-src 'none'; sandbox"]
      assert ["private, max-age=31536000, immutable"] = get_resp_header(conn, "cache-control")
    end

    test "is asked for again when the link's version is an old one", %{conn: conn, user: user} do
      {:ok, recipe} = Tore.Recipes.create(home_scope(), %{title: "Gryta", drawing: @svg})
      conn = get(authed(conn, user), "/images/drawings/#{recipe.id}?v=old")
      assert get_resp_header(conn, "cache-control") == ["private, no-cache"]
    end

    test "is a 404 without one", %{conn: conn, user: user} do
      {:ok, recipe} = Tore.Recipes.create(home_scope(), %{title: "Gryta"})
      assert conn |> authed(user) |> get("/images/drawings/#{recipe.id}") |> response(404)
    end
  end

  describe "a food's picture" do
    test "that came with the app is a file, and one drawn since comes from the bank", %{
      conn: conn
    } do
      user = user_fixture()

      svg =
        ~s|<svg xmlns="http://www.w3.org/2000/svg" viewBox="-50 -50 100 100">| <>
          ~s|<circle r="40" fill="#a3d050"/><circle r="9" fill="#fff3d6"/></svg>|

      food = %{name: "kohlrabi", stands_for: "kohlrabi; kålrabbi", svg: svg}
      {:ok, _} = Tore.PictureBank.add_food(home_scope(), food)

      drawn = conn |> authed(user) |> get("/images/food/kohlrabi.svg")
      assert response(drawn, 200) == svg
      assert response_content_type(drawn, :svg) =~ "image/svg+xml"
      assert get_resp_header(drawn, "content-security-policy") == ["default-src 'none'; sandbox"]

      assert conn |> authed(user) |> get("/images/food/onion.svg") |> response(200) =~ "<svg"
      assert conn |> authed(user) |> get("/images/food/unicorn.svg") |> response(404)
      assert conn |> get("/images/food/kohlrabi.svg") |> redirected_to() == "/login"
    end
  end

  test "what the undrawn dishes are made of, for their sketches", %{conn: conn} do
    svg = ~s(<svg xmlns="http://www.w3.org/2000/svg" viewBox="-100 -100 200 200"></svg>)
    foods = [%{name: "vatten", quantity: 1}, %{name: "lax", quantity: 1}]
    {:ok, plain} = Recipes.create(home_scope(), %{title: "Lax", ingredients: foods})
    {:ok, drawn} = Recipes.create(home_scope(), %{title: "Ritad", drawing: svg})

    for {name, icon} <- [{"vatten", "water"}, {"lax", "salmon"}] do
      Tore.Repo.update_all(
        from(i in Tore.Recipes.Ingredient, where: i.name == ^name),
        [set: [icon: icon]],
        Tore.Scope.repo_opts(home_scope())
      )
    end

    # The food comes first, whatever the recipe says it's cooked in.
    id = to_string(plain.id)
    got = conn |> authed(user_fixture()) |> get("/images/undrawn") |> json_response(200)
    assert %{"art" => %{^id => ["salmon", "water"]} = art, "cuts" => %{}} = got
    refute Map.has_key?(art, to_string(drawn.id))
    assert conn |> get("/images/undrawn") |> redirected_to() == "/login"
  end
end
