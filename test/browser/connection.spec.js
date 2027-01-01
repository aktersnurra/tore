// What's tapped gets there, or is put back, whatever the connection does (assets/js/alive.js, ask.js).
const {test, expect} = require("@playwright/test")

/* The page's line to the server, in the test's hands. `drop` closes it and keeps it closed until `restore`. `mute` is
   what a phone that slept is left with: it looks open and carries nothing, though a new one would work. */
const wire = async page => {
  let down = false, lines = []
  await page.routeWebSocket(/\/live\/websocket/, ws => {
    if (down) return ws.close({code: 1001})
    const server = ws.connectToServer(), line = {ws, mute: false}
    lines.push(line)
    ws.onMessage(m => line.mute || server.send(m))
    server.onMessage(m => line.mute || ws.send(m))
  })
  await page.route(/\/live\/longpoll/, route => (down ? route.abort() : route.continue()))
  const mute = () => lines.forEach(line => (line.mute = true))
  return {
    mute,
    async drop() {
      down = true
      mute()
      await Promise.all(lines.splice(0).map(({ws}) => ws.close({code: 1001})))
      await connected(page, false)
    },
    async restore() {
      down = false
      await connected(page)
    },
  }
}
// By the page's own mark, which comes when its hooks have been told.
const connected = (page, is = true) => {
  const main = expect(page.locator("[data-phx-main]"))
  return is ? main.toHaveClass(/phx-connected/) : main.not.toHaveClass(/phx-connected/)
}

const visit = async (page, path) => {
  await page.goto(path)
  await connected(page)
}

// Something of this test's own on the list, and the shop open with it on the shelf.
let made = 0
const shopWith = async (page, info) => {
  const name = `Sak ${info.workerIndex}x${++made}x${Date.now() % 1e6}`
  await visit(page, "/today?at=shop")
  const line = page.locator(".till-strip form.line input")
  await line.fill(name)
  await line.press("Enter")
  const good = page.locator(".good").filter({has: page.getByRole("button", {name: `${name}, ändra`})})
  await expect(good).toBeVisible()
  // Not by where it is on the screen: the shelves roll, and things on them move.
  return {
    name,
    good,
    toss: () => good.locator(".thing").dispatchEvent("click"),
    turn: () => good.locator(".edge").dispatchEvent("click"),
  }
}
const inBag = good => expect(good).toHaveClass(/\bin\b/)
const onShelf = good => expect(good).not.toHaveClass(/\bin\b/)
// Until the server has answered, a thing that's tapped stays as it is.
const answered = page => expect(page.locator("#kitchen")).not.toHaveAttribute("data-phx-ref-src")
const row = (page, name) => page.locator(`[data-swipe-event][data-name="${name}"]`)

let line
test.beforeEach(async ({page}) => {
  line = await wire(page)
  await page.goto("/dev/login")
})

test("what goes in the bag while the connection is down is bought when it's back", async ({page}, info) => {
  const {name, good, toss} = await shopWith(page, info)
  await line.drop()
  await toss()
  await inBag(good)
  await line.restore()

  // It can be tapped again: out, and in.
  await answered(page)
  await toss()
  await onShelf(good)
  await answered(page)
  await toss()
  await inBag(good)
  await answered(page)
  await visit(page, "/shop")
  await expect(row(page, name)).toHaveCount(0)
})

test("what's in the bag can be taken out after the connection was lost", async ({page}, info) => {
  const {name, good, toss} = await shopWith(page, info)
  await toss()
  await inBag(good)
  await answered(page)
  await line.drop()
  await line.restore()
  await toss()
  await onShelf(good)
  await answered(page)
  await visit(page, "/shop")
  await expect(row(page, name)).toHaveCount(1)
})

test("a line that looks open and carries nothing is replaced, and a question is asked again", async ({page}, info) => {
  const {turn} = await shopWith(page, info)
  line.mute()
  await turn()
  // Phoenix alone takes at least half a minute.
  await expect(page.locator(".napkin")).toBeVisible({timeout: 12_000})
})

test("a change that got lost is put back, said, and can be made again", async ({page}, info) => {
  const {good, toss} = await shopWith(page, info)
  line.mute()
  await toss()
  await inBag(good)
  await expect(page.locator(".roomhead")).toContainText("Kontakten bröts", {timeout: 12_000})
  await onShelf(good)
  await toss()
  await inBag(good)
})

test("a row ticked on the list while the connection is down goes when it's back", async ({page}, info) => {
  const {name} = await shopWith(page, info)
  await visit(page, "/shop")
  await expect(row(page, name)).toHaveCount(1)
  await line.drop()
  await row(page, name).locator(".tick-box").dispatchEvent("click")
  // It waits a while for a second tap, and then folds away.
  await expect(row(page, name)).toHaveClass(/is-ticking/)
  await page.waitForTimeout(500)
  await line.restore()
  await expect(row(page, name)).toHaveCount(0)
})

test("the browser's back from the shop leaves the kitchen as it stands", async ({page}) => {
  const walk = async (to, strip) => {
    await page.locator(`[data-role=${to}]`).dispatchEvent("click")
    await expect(page.locator(".till-strip")).toHaveCount(strip)
  }
  // Into the shop from another page, and then about in the kitchen, which LiveView isn't asked for.
  await visit(page, "/plan")
  await walk("menu-shop", 1)
  await page.locator("#kitchen").evaluate(el => (el.same = true))
  await walk("tab-table", 0)
  await expect(page).toHaveURL(/\/today$/)
  await walk("menu-shop", 1)
  await expect(page).toHaveURL(/at=shop/)
  await page.goBack()
  await expect(page).toHaveURL(/\/today$/)
  await expect(page.locator(".till-strip")).toHaveCount(0)
  await page.waitForTimeout(500) // for a page that would be fetched
  expect(await page.locator("#kitchen").evaluate(el => !!el.same)).toBe(true)
})
