defmodule Tore.Mcp.Cards do
  @moduledoc """
  The cards Tore draws in Claude (MCP Apps, `io.modelcontextprotocol/ui`): each is one HTML page a
  host shows beside a tool's result. A page loads nothing but the host's typeface; the script and styles
  they share (`priv/mcp/card.js`, `card.css`) are put into each when Tore is compiled. See
  `.docs/specs/mcp-app.md`.
  """

  @mime_type "text/html;profile=mcp-app"
  @dir Path.join(:code.priv_dir(:tore), "mcp")
  @shared for file <- ~w[card.css card.js], do: {file, Path.join(@dir, file)}
  @names ~w[list]

  for {_file, path} <- @shared, do: @external_resource(path)
  for name <- @names, do: @external_resource(Path.join(@dir, name <> ".html"))

  @pages Map.new(@names, fn name ->
           page = File.read!(Path.join(@dir, name <> ".html"))

           html =
             Enum.reduce(@shared, page, fn {file, path}, html ->
               String.replace(html, "{{#{file}}}", File.read!(path))
             end)

           {"ui://tore/" <> name, html}
         end)

  @doc "The page a card's tool names in its `_meta`."
  @spec uri(String.t()) :: String.t()
  def uri(name) when name in @names, do: "ui://tore/" <> name

  @doc "What `resources/list` answers."
  @spec list() :: [map()]
  def list,
    do: for(name <- @names, do: %{"uri" => uri(name), "name" => name, "mimeType" => @mime_type})

  @doc "One page, as `resources/read` answers it."
  @spec read(String.t()) :: {:ok, map()} | :error
  def read(uri) do
    with {:ok, html} <- Map.fetch(@pages, uri) do
      {:ok,
       %{
         "uri" => uri,
         "mimeType" => @mime_type,
         "text" => html,
         "_meta" => %{
           "ui" => %{
             "domain" => domain(),
             "prefersBorder" => false,
             # Claude's own typeface, which it hands every card.
             "csp" => %{"resourceDomains" => ["https://assets.claude.ai"]}
           }
         }
       }}
    end
  end

  # The origin Claude serves a card from: the first 32 hex digits of the SHA-256 of the server's URL.
  defp domain do
    hash = :crypto.hash(:sha256, ToreWeb.Endpoint.url() <> "/mcp") |> Base.encode16(case: :lower)
    binary_part(hash, 0, 32) <> ".claudemcpcontent.com"
  end
end
