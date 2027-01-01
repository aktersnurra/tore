// The app as it runs, in a phone-sized browser, with a database of its own that's made anew each time.
const {defineConfig} = require("@playwright/test")
const os = require("node:os"), path = require("node:path")

const PORT = process.env.PORT || "4010"
const db = path.join(os.tmpdir(), `tore_browser_${PORT}.db`)

module.exports = defineConfig({
  testDir: ".",
  outputDir: path.join(os.tmpdir(), "tore_browser_results"),
  fullyParallel: true,
  workers: 3,
  timeout: 30_000,
  forbidOnly: !!process.env.CI,
  reporter: "list",
  use: {
    baseURL: `http://localhost:${PORT}`,
    viewport: {width: 390, height: 844},
    hasTouch: true,
  },
  webServer: {
    command: `rm -f ${db}* && mix do ecto.create --quiet + ecto.migrate --quiet + run test/browser/seed.exs && mix phx.server`,
    cwd: path.join(__dirname, "../.."),
    env: {MIX_ENV: "dev", TORE_DEV_DB: db, TORE_BROWSER_TEST: "1", PORT},
    url: `http://localhost:${PORT}/login`,
    timeout: 120_000,
  },
})
