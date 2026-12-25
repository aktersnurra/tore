defmodule ToreWeb.Router do
  use ToreWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {ToreWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug ToreWeb.Plugs.Locale
  end

  pipeline :require_auth do
    plug ToreWeb.Plugs.Auth
  end

  # A recipe's picture by its signed link (ToreWeb.RecipeImage): the signature is the
  # permission, so no session, no login and no database, for every tile on a page at once.
  scope "/images/pictures", ToreWeb do
    get "/:signature/:key", RecipeImageController, :signed
  end

  # Public routes — no authentication required
  scope "/", ToreWeb do
    pipe_through :browser

    get "/login", SessionController, :new
    get "/auth/oidc", OidcController, :request
    get "/auth/oidc/callback", OidcController, :callback
    delete "/logout", SessionController, :delete
  end

  # MCP for someone's own Claude: Pocket ID signs them in, Tore checks the token (.docs/specs/mcp.md).
  pipeline :mcp_metadata do
    plug :accepts, ["json"]
  end

  scope "/.well-known", ToreWeb do
    pipe_through :mcp_metadata

    get "/oauth-protected-resource", McpMetadataController, :show
    get "/oauth-protected-resource/mcp", McpMetadataController, :show
  end

  pipeline :mcp do
    plug :accepts, ["json"]
    plug ToreWeb.McpAuth
  end

  scope "/mcp", ToreWeb do
    pipe_through :mcp

    post "/", McpController, :create
    get "/", McpController, :unsupported
    delete "/", McpController, :unsupported
  end

  if Application.compile_env(:tore, :dev_routes) do
    scope "/dev", ToreWeb do
      pipe_through :browser

      get "/login", DevSessionController, :create
    end
  end

  # Authenticated users
  scope "/", ToreWeb do
    pipe_through [:browser, :require_auth]

    get "/images/recipes/:id", RecipeImageController, :show
    get "/images/drawings/:id", RecipeImageController, :drawing
    get "/images/undrawn", RecipeImageController, :undrawn
    # Those that came with the app are files, which never get here.
    get "/images/food/:file", RecipeImageController, :food
    get "/", HomeController, :show

    live_session :welcome, on_mount: [{ToreWeb.Live.Auth, :require_authenticated}] do
      live "/welcome", WelcomeLive
    end

    live_session :authenticated,
      on_mount: [
        {ToreWeb.Live.Auth, :require_authenticated},
        {ToreWeb.Live.Auth, :require_language}
      ] do
      live "/today", KitchenLive
      live "/plan", PlannerLive
      live "/recipes", RecipeLive
      live "/recipes/:id/cook", KitchenLive, :cook
      live "/recipes/:id/cards", CookLive
      live "/shop", ShopLive
      live "/pantry", PantryLive
      live "/budget", BudgetLive
      live "/deals", DealsLive
      live "/budget/receipts/:id", BudgetLive, :receipt
      live "/prep", PrepLive
      live "/settings", SettingsLive
      live "/settings/:section", SettingsLive
      live "/capture", CaptureLive
    end
  end
end
