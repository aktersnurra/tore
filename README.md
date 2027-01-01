<p align="center">
  <img src="priv/static/images/logo.svg" alt="" width="128">
</p>

<h1 align="center">Tore</h1>

<p align="center">
  Plans the week's dinners, writes the shopping list, knows what's at home, and cooks along with you.<br>
  One kitchen on your phone or your desk, for you and whoever you live with.
</p>

![The kitchen: seven plates on a table, the cupboard above it, the shopping bag and the recipe book beside it](docs/images/table.webp)

Tore is a self-hosted web app in Swedish. (A household can choose English, which covers every page
but the kitchen itself.) It's named after [Tore Wretman](https://sv.wikipedia.org/wiki/Tore_Wretman), who taught Sweden to cook.

## What it does

- **The week is a table.** Seven plates, tonight in the middle. Drag a plate to another day, set a
  lunch beside it, or tap a day and pick a dish. On Friday to Sunday Tore can fill the empty ones
  for next week, from your recipes, what's at home and what's on offer.
- **The list writes itself** from the plan, less what's at home. In the shop you tap what you've put
  in the bag, and the shelves learn the order you walk your store in.
- **It knows about what's at home** from what you bought, cooked and told it. What goes off soonest
  is on the shelf in front of you, and what has probably run out says "slut?".
- **It cooks with you.** Every step is acted out: the knife, the pan, the pot and how brown the fish
  should be. Everything is timed to be ready together.
- **Recipes** come from a link, a photo or a conversation. Every dish is drawn from what's in it.
- **Say it to Tore.** "Swap Thursday for something with fish", or a photo of a receipt, a recipe or
  the fridge. Most of what Tore changes can be undone.
- **What it costs.** A budget for the week, receipts read from a photo or a PDF, and the offers in
  your stores (ICA so far).
- **Your own Claude can do it too.** Tore is an MCP server: plan, shop and cook from the Claude app,
  on your own plan. See [docs/guides/mcp.md](docs/guides/mcp.md).
- **Several households** can share one server. They share the bank of drawings and the stores'
  offers, and nothing else.

![On a phone: the shop, what's at home, a recipe, and the salmon in the pan](docs/images/phone.webp)

## Try it

You need Elixir 1.20 with Erlang/OTP 29, and Node for the assets.

```sh
mix setup        # dependencies, database, assets
mix phx.server   # http://localhost:4000
```

Sign in with the dev sign-in on the first page. Everything works but the AI and the recipes' own
photos; those need the next step.

## With everything on

```sh
bin/dev
```

The first run writes a `.env` and stops, so that you can fill it in. After that it starts
[Garage](https://garagehq.deuxfleurs.fr/) (S3-compatible storage for photos, in Docker), makes its
bucket, and starts Tore with AI on. Besides Docker with Compose, it uses:

| | For |
|---|---|
| [`pi`](https://github.com/earendil-works/pi) 1.12 or later, and `jq` | everything AI |
| `vipsthumbnail` (libvips) | small versions of photos. Without it they're shown in full size |
| `pdftoppm` (poppler) | receipts that are PDFs. Without it, photos of receipts still work |

`.env` holds the two Garage credentials, which you make up yourself (its comments say how they
look), and the model keys. Keys it leaves out are read from
[`pass`](https://www.passwordstore.org), if you use it: `anthropic/api_key_tore` and
`openrouter_api_key`, or the entries named in `TORE_PASS_ANTHROPIC` and `TORE_PASS_OPENROUTER`.

To start over with empty storage: `docker compose down -v`, then `bin/dev`. In a jj workspace
(`tore.workspaces/<name>`), `bin/dev` uses the main checkout's `.env` and Garage.

## Settings

All of them are environment variables. In production the ones in bold must be set.

| Variable | |
|---|---|
| **`SECRET_KEY_BASE`**, **`PHX_HOST`**, **`DATABASE_PATH`** | Phoenix's own, and the SQLite file |
| **`OIDC_ISSUER`**, **`OIDC_CLIENT_ID`**, **`OIDC_CLIENT_SECRET`** | signing in, below |
| `GARAGE_HOST`, `GARAGE_PORT`, `GARAGE_ACCESS_KEY_ID`, `GARAGE_SECRET_ACCESS_KEY` | where photos are kept |
| `TORE_PI_COMMAND` | starts pi: `harness/pi-session`, or an ssh command to another machine. Without it all AI is off |
| `ANTHROPIC_API_KEY` or `OPENROUTER_API_KEY` | the model key, in the environment pi starts in |
| `OPENROUTER_API_KEY` | in Tore's own environment: Jev, a small model that sorts new names and picks offers |
| `TORE_PI_MODEL` | the chat and the jobs, `anthropic/claude-sonnet-5-6` unless set |
| `TORE_PI_LIGHT_MODEL` | small jobs, `anthropic/claude-haiku-5-5` unless set |
| `TORE_PI_MCP_URL` | `/mcp` as pi reaches it, when that isn't the app's own address |
| `MCP_OIDC_AUDIENCE` | lets people's own Claude in: `https://<your host>/mcp` |
| `TZ` | the household's time zone. "Tonight" and "Saturday" go by the server's clock |

### Signing in

Tore has no passwords of its own: it uses [Pocket ID](https://pocket-id.org). There:

1. Make a group `tore` for everyone who may use Tore, and a group `tore-ai` for those who may use
   the server's AI. Give `tore-ai` the custom claim `tore_ai` = `true` (`AI_CLAIM` renames it).
2. Make an OIDC client for Tore, allowed only for the group `tore`, with the callback
   `https://<your host>/auth/oidc/callback`. `OIDC_REDIRECT_URI` is for when it has to be another.

To let a friend in, add them to `tore`. They get a household of their own when they sign in, or join
the one that has added their username in Settings. A household has AI when a member in `tore-ai`
pays for it, up to a limit each month.

## How it's built

Phoenix LiveView and SQLite. The kitchen is plain JavaScript and SVG, without a framework.

- **AI goes through one door.** Tore writes no prompts. pi works in Tore through the same `/mcp`
  tools your own Claude uses, in the chat or on a job from [`harness/tasks/`](harness/tasks). A new
  AI feature is a tool or a task file.
- **Everything AI changes is a run.** pi proposes, plain code checks it, and it's saved together
  with how to undo it (`lib/tore/harness`).
- **The plan and the list are event-sourced**: what they are follows from what has happened to them
  (`lib/tore/planning`, `lib/tore/shop`).
- **A household's data needs its scope.** Every function takes a `Tore.Scope`, and the repo raises on
  a query without one.
- **Food is drawn, not generated.** Each food is an SVG with a name, the words in an ingredient's
  name choose between them (`Tore.Pantry.PictureWords`), and what's missing is drawn once for
  everyone.

| To read | |
|---|---|
| [SPEC.md](SPEC.md) | what Tore is and does, in full. The source of truth |
| [docs/specs/kitchen.md](docs/specs/kitchen.md) | the kitchen: the table, the stove, how a recipe becomes moves |
| [docs/specs/ui.md](docs/specs/ui.md) | how every page looks and behaves |
| [harness/AGENTS.md](harness/AGENTS.md) | what pi is told |
| [CHANGELOG.md](CHANGELOG.md) | what has happened |

## Tests

```sh
mix test        # needs nothing running: models, storage and the web are stood in for
mix precommit   # warnings, unused dependencies, formatting, tests
```

What only a browser shows, such as taps while the connection is down, has tests of its own in `test/browser`. They
run the app on a database made for them:

```sh
mix assets.build
cd test/browser && npm ci && npx playwright install chromium
npm test
```

## Deploying

CI tests every push to master, and moves the branch `deploy` to a commit that passed. The server, a
FreeBSD jail, picks it up from there with serai: the app's side of that is `apps/tore` in the
infrastructure repo, whose `env.template` names every variable above. By hand it's
`serai up tore --revision master`.
