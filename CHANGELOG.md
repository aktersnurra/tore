# Changelog

All notable changes to Tore are recorded here. The app is pre-production, so
entries are grouped by feature milestone rather than released versions.

Format loosely follows [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

### Buttons that go on working (2026-12-31)

- After the phone had slept or changed networks, the connection could look open and carry nothing, and taps were lost for up to a minute. It's now tried when you come back and when you tap, and replaced within seconds if it doesn't answer (`assets/js/alive.js`).
- What's tapped in the kitchen while the connection is down is sent when it's back. A thing put in the bag just then used to look bought, wasn't, and couldn't be tapped again until the page was reloaded.
- The same goes for the list: a row swiped away or ticked while the connection is down goes when it's back. A question the page had asked when it went, such as what a label says, is asked again; a change that may not have got there is put back as it was, and said (`assets/js/ask.js`).
- What's in the bag can be taken out again after a lost connection. It used to stay there, since only the connection remembered it.
- What you told Tore goes back on the line if it didn't reach him, instead of "Tore ordnar det" for good. Ångra says so when it can't be undone any more.
- The browser's back, from the shop or the shelves to the table, no longer fetches the whole kitchen again.
- Tests in a browser, with the connection cut (`test/browser`), run in CI and have to pass before a deploy.
- Plan's month opens on today's month. On 1 January 2027 it opened on December.

### Pictures that make sense, a line to Tore that fits a phone, and a new icon (2026-12-26)

- An ingredient's picture comes from the words in its name (`Tore.Pantry.PictureWords`): "vitlöksbaguetter" is a baguette, "kycklingbuljong" stock and "olja från soltorkade tomater" oil. Every household gets it at once, for what it has already too, and no model is asked. Jev picks only for names whose words say nothing.
- 75 more pictures, among them mince, red onion, spring onion, feta, parmesan, dill, fennel, cinnamon, curry, stock, tomato purée, ketchup, yeast and presents. The grey package, which half the spices and sauces wore, is only for what isn't groceries; food nothing is known of has a grocery bag.
- The stove cooks a food as its kind (`Icons.kind/1`): red onion as onion, mince as beef. Recipes without moves of their own are read better for it, since more of what they name is recognised.
- "Säg till Tore" is a real text box on every page. On a phone it unfolds over the keyboard to the width of the screen, grows with what you write, and has the photo and the arrow on a row of their own. What's written or photographed on another page comes along into the chat, which used to open empty. The chat has the same box, and shows the photos waiting to be sent, each with a ×.
- A recipe has no ⋯ and no round buttons: a slip of paper, "‹ Recept", leads back, a bookmark ribbon makes it a favourite, "Redigera" and "Ta bort" are a row on the page, and "Stegen som kort" is by the method. Every page a step in has the same slip, saying where it leads.
- A break at the stove is only a break: what's cooking fills the screen, with when the break is over and what comes next. The coffee cup, the washing-up and the laid table are gone.
- New icon: Tore behind the tablecloth. It's drawn (`priv/static/images/logo.svg`), with sizes of its own for the browser tab, iPhone and Android.
- The README is written anew, with pictures.

### Less of it, and faster (2026-12-26)

- Tore makes no pictures with an image model any more: the OpenRouter image client, the prompts, the settings and the nightly job are gone. Dishes are drawn by `finish_recipe`; a page's own photo and one you took stay.
- What nothing used is gone: runs waiting for someone (`Runs.confirm/3`, `review_question/1`, the weekly sweep), `Tore.PlanHealth`, the metrics nobody read, node clustering, the uploads folder, daisyUI, the stock components, 45 icons and the CSS for things since redrawn. No table changed: `runs.question`, `runs.discard_reason`, `recipes.video_url` and `llm_usage`'s token counts are columns nothing reads.
- A page that stands still costs nothing. Tore's blinking had the browser draw the whole page 60 times a second; now he blinks by a clock.
- The kitchen reads the pantry, the list and the plans once for all the dishes on the table, and once for changes that come together. The budget prices all its weeks from one lookup. The kitchen, Plan and the budget take a third to a half of the time on the server.
- The shelves and Erbjudanden open in less than half the time on a phone.
- Pages sent over the socket are compressed (4 to 14 times smaller), the barcode reader too (411 kB, was 947), and the foods' pictures are kept for a day instead of asked about on every page.
- Sonnet 5.6 is the model unless `TORE_PI_MODEL` says otherwise, and `bin/dev` finds the key at `anthropic/api_key_tore` in pass.

### Bordet: the app as one kitchen (2026-12-25)

- `/today` is a kitchen seen from above that never scrolls: seven plates on a table, the shelf with what's at home, the shopping bag, the recipe book, a frying pan that finds dishes for what's put in it, and a stove. Drag a plate to swap two days; Ångra is in the speech bubble. `docs/specs/kitchen.md`.
- Lunch has a small plate beside the day's dinner: set out empty on weekends and days off, and anywhere else with "Lunch också" or by dropping a dish there.
- Buns, bread and cakes are planned as baking, a third place on a day (`sat_bake`), beside the dinner and not instead of it. They stand on a cake stand by the table. Plan shows them as a line under the dinner, a day's sheet adds them, the list and the week's cost count them, and pi plans them with `meal: "bake"`.
- The shelf opens the pantry: fridge, freezer, cupboard and crates with everything at home on its shelf, dates as tags. Drag a thing to the pan to find a dish, to the bag to buy another, or from the fridge to the freezer. "Att äta först" shows only what's going off.
- What's bought by weight or volume is kept a package at a time (`Tore.Pantry.Packs`; new migration drops the one-row-per-ingredient index): 600 g and 820 g of chicken are two rows with a date each, and a dinner takes the one that goes off first. Eggs, onions and greens are still one row. A used-up row that's bought again starts from what was bought; it used to add the old amount.
- A dinner is cooked at the stove, one acted-out step at a time, with only the gear the step needs. Food goes from raw to burnt on a scale tied to the clock; dragging the plate to how yours looks moves the clock and is remembered on the phone. Dinner and sides are timed backwards from when you eat.
- Food at the stove does what food does, by the clock: butter foams and browns, shrimp curl, spinach slumps, rice drinks its water, pasta goes soft, water comes to the boil, a sauce sinks and leaves a ring, egg white sets from the edge, a lid rattles. Dough can be poked.
- Recipes got `moves` (steps the stove can act out) and `drawing` (the dish as SVG), both nullable (new migration). pi writes them in `finish_recipe` with `save_moves` and `draw_dish`. A recipe without moves has them read from its step text, with no model. `Tore.Recipes.finish_missing_moves/0`, run by hand, does the recipes from before; it costs a pi job each.
- A full fridge, freezer, cupboard or crate has more shelves further down: a tag says how many things, and leaning in (or the wheel, on a wide screen) rolls to them.
- A dinner cooked early moves to tonight, and trades places with what was there.
- Tore can be asked from the stove on a phone too, and a question of his is answered with Ja or Nej.
- A dinner on the stove shows as a steaming pan on the way back to the table, on every page.
- What's at home stands in an open wooden cupboard over the table, not on a white board, and what's probably run out says "slut?".
- Erbjudanden is laid out as the store is: a shelf for each department, signs hanging from the awning to go to them by, and books and televisions in a crate of their own (`deals.section`, new migration). The same offer at two stores is one, "köp 3 betala för 2" has a price tag, and what you tap flies into the bag. ICA Maxi stores can be added. Nothing that isn't groceries is asked about, so a big store costs no more.
- "Lägg på veckan" on a recipe opens seven small plates by the button, and says which dish it takes the place of.
- The five tabs and the menu are now a counter with the table, a line to Tore and a wooden drawer with every other page.
- A desk has a layout of its own: no bar at the foot, but a shelf along the left wall with every place on it and Tore below. Beside the table the shopping list is taped to the bag, to write on, and the recipe book lies open, to drag dinners from. The stove, the shop, the shelves and the chat are laid out for the breadth.
- New look on every page (tokens "Köket"): each starts with a coloured wall and its thing, dishes lie on plates, a recipe opens on the tablecloth, and its ingredients have pictures. Two typefaces, from Google Fonts for now.
- The step cards moved from `/recipes/:id/cook` to `/recipes/:id/cards`, in the recipe's ⋯. HomeLive is gone.
- Each part of a partitioned test run has its own database (`MIX_TEST_PARTITION`).
- Tore serves its own fonts (Shantell Sans and Familjen Grotesk, `priv/static/fonts`, OFL); nothing is loaded from Google.
- All 99 ingredient pictures are drawn by Claude in the dishes' style, in place of Iconito's.
- `recipes_to_finish` (MCP): the recipes without moves or a drawing, and how to write them, so the person's own Claude finishes old recipes on their plan. It replaces `Tore.Recipes.finish_missing_moves/0`, which paid pi for each.
- No photo is made on its own any more: `finish_recipe` draws the dish instead, and the nightly `draw_missing_pictures` job is gone. "New picture" on a recipe still asks the image model.
- The bag opens a shop: a stall whose shelves hold the list in walking order, sized so it's all in sight. What's in the bag leaves its label crossed out; the label, the bag and Ångra each take it out again.
- The shop's counter has a slip with what the week has cost of its budget. Pulled out, it says where the week lands, and takes a receipt's photo without leaving the kitchen. What's on offer wears its price.
- A picture bank every household shares (`Tore.PictureBank`, new migration): what no picture fits is drawn once by pi (the nightly `draw_foods` job, at most once a week in a household; MCP `picture_bank` and `draw_food` for someone's own Claude) and is there for everyone after. A dish is drawn out of the pieces the bank has, and leaves its new ones there.
- 31 more pictures came with the app: leek, beetroot, soy and other foods, and what isn't eaten, such as dish soap and toilet paper, which used to show a jam jar.
- A dinner that has been cooked says when, on the table and on Plan, and asks for nothing more. It used to say its food was missing, since cooking had used it up, and offered to put it on the list.
- What's cooked already is warmed ("Värm", where "Laga" stands): the finished dish goes back in the pan and gets hot, in two steps. It used to be cooked from raw, and took its food from the shelf a second time.
- Recipes keeps the kinds under its title when the search or the filters open, the search field is ready to write in, a filter narrows a search, and a search that finds nothing in one kind shows the way to what it finds in all. The recipe book on the table has the same five kinds.
- On Plan the arrows, Vecka/Månad and "Planera" stay where they are whatever the week or month is called.
- With a keyboard, what opens over a page has the focus and gives it back when it shuts, Tab stays inside a sheet, and the arrow keys go along a row of tabs.
- Tore's line and the kitchen's counter are one worktop on a desk, under the same evening light.
- Ångra on Plan goes back through each change made while the line is up. The budget has it too, and so does a recipe that was being written when it was cancelled. A sheet opened meanwhile lies over the line, whose time waits.
- "Before you start" lays what's missing on the cloth as pictures; what you tap is at home after all.
- A method written by hand, a line at a time, shows as numbered steps from the start.
- On Erbjudanden the open crate's lid comes along down the page, and on a phone the bag ducks behind the counter while you scroll.
- The kinds of recipe (All, Dinner, Baking, Sauces & sides, Assemblies) stand side by side at the top of Recipes and stay in sight down the page; a kind was only reached by scrolling to its shelf.
- The laptop has no sidebar any more: every place stands on the counter at the foot of the screen, with the line to Tore in the middle. This week, favourites and collections were lists in the sidebar; the table, Plan and Recipes have them.
- Going to a page is a walk: it slides the way the place lies from the table, and its thing is carried there from the counter or the drawer. Each thing has a small move of its own.
- Plan lays the week on the tablecloth: seven plates with a place card each, lunches and baking on small plates beside. The month is a calendar's page.
- No page is a column of lines any more. Shop, Hemma and the offers are boxes with a coloured lid and a picture on every row, an offer's price is on a tag, the budget's figures lie on slips of paper, and Settings stands in two columns on a laptop.
- A development database made before 2026-11-20 gets the tables that were written into migrations it had already run (`budget_changes`, `deal_picks`), and its weekly budget moves over; `/today` and Plan failed on one.
- A tall phone gets a longer table, so the plates have room between them; it goes round again while its edge is the clock.
- Tore himself stands behind the line you tell him things on: up at the table, looking over the edge of the counter on every other page. He listens while you write, thinks while pi works, nods at the answer, and is asleep late at night until you touch him. An empty chat has him too.
- The shop has a sign for each department, in the order you walk your store. The paper bag has sides and an inside, the pans and the saucepan have real handles, and the patch of sun keeps to the tablecloth.
- Tore no longer suggests cooking what is past its date: he says it has gone off and shows you where it stands.
- Four icons that pointed at nothing (the send button's among them) show again, and a test keeps every icon in the project.
- Inköp and Hemma open in the kitchen from everywhere: the counter, the drawer, a recipe, and the app's first page. Each room has an address (`/today?at=shop`, `?at=home`), so a reload stays there and the browser's back goes to the table. "Lista" shows the same things as a plain list, with ‹ back to the room, and "Skanna" by the stall opens the barcode scanner.
- Amounts are written the same everywhere, with a decimal comma ("1,5 l"), and what the AI cost was for is always in words.
- A dish nobody has drawn yet is the same sketch of its foods on every page as on the table; Plan, Recipes and the recipe's page showed an icon or a round photograph. A photograph leans by the plate on the recipe's page, drawn or not.
- A setting's page and Förbered veckan stand on their place's wall, with ‹ in its corner. A receipt opens in the same sheet as everything else. Links from Shop to Hemma and Erbjudanden have those places' own things on them.
- One sheet and one set of buttons everywhere: whatever opens over a page is the same sheet of paper with its × in the same corner, on a phone it can be pulled down by its head, and the notes on the table shut from that corner too. A day on Plan, the recipe form, a link to read and Sätt ihop were panels of their own.
- The kitchen follows the day: sun through the window that moves over the tablecloth, a lamp when it has set, a dinner that steams when it's cooked and leaves crumbs and cutlery when it's eaten.
- Tapping on while food is still falling into the pan no longer leaves it beside the pan.

- A dinner cooked ahead, or left from another day, stands under a glass dome on the table and on Plan. It's to be heated, and nothing is bought for it.
- The evening comes to every page: the walls dim, a lamp is on, and the food keeps its colours.
- Tapping a day on Plan opens it on a piece of the tablecloth, with its lunch and baking beside it. Changing the dish opens the recipe book in the same sheet, and every change is answered with Ångra in the same place.
- A recipe is written, and changed, in the book itself: the plate fills with what you write down, there's always an empty line for one more, and Enter goes on to the next. Changing one ingredient's name used to drop all the others.
- The parts of "Sätt ihop" are picked as plates.
- With a dinner begun, the frying pan on the counter holds its food and is the way back to the stove.
- Every crate on Erbjudanden keeps its lid in place when it opens, and on a phone the bag stays in the corner.
- On a phone Tore ducks behind the counter while you scroll down a page.
- Asked on the page, not by the browser: removing a member and replacing the week's prep guide. A store taken down comes back with Ångra, and a changed budget is answered.
- A room (Inköp, Hemma) fills the whole screen on a tablet or a phone on its side; there was an empty strip under it.
- Plan's buttons can be pressed again on a laptop; the page's head lay over them.

### A setting for Tore planning the week (2026-12-11)

- Settings → Tore has "Plan the coming week", a switch on the list, on by default (`households.plans_week`, new column). Off, the Friday-to-Sunday `plan_week` job skips the household; Plan's "Plan the open days" and the chat still plan when asked.

### Plan says when Tore planned the week itself (2026-12-08)

- A week the Saturday `plan_week` job planned shows "Tore planerade veckan själv den 5 december." under Plan's views, with Ångra. Ångra takes back the dinners Tore put there that still stand from today on; a day changed since, by a tap or in the chat, stays, and so does the shopping list the job made.
- Runs keep the pi session that made them (`runs.session`, new column), so a job's runs can be found (`Tore.Harness.Runs.applied_in_session/3`, `Tore.Agent.session/1`).

### Hemma on a phone, and things moved to the freezer (2026-12-01)

- Hemma's sheet changes any amount: − and + step by a pack, or 100 g or ml, 10 cl, ½ kg or l, else one (`Tore.Shop.amount_step/1`, Shop's sheet uses it too), and the field has a Save button on a text keyboard. It used the number pad, which on an iPhone has no return key and no letters, so a typed amount could never be saved.
- A row is moved between Kyl, Frukt & grönt, Frys and Skafferi from its sheet (`Tore.Pantry.move/3`, new column `pantry_items.place`). Into Frys it keeps three months, out of it two days, both guesses. Used up and bought again, it goes where its section puts it. Ångra keeps where it was.
- Shop has Hemma beside Erbjudanden, in a row of pills under "kvar · vecka".

### A receipt ticks off the list, and the list on a phone (2026-12-01)

- Erbjudanden is a tap from Shop: a pill to the right of "kvar · vecka", with how many offers on what the meals call for or the household usually buys aren't on the list yet.
- A logged receipt ticks off what it bought: pi `check_off`s each item on this week's list that a line is or stands in for (satsumas for klementiner, any milk for mjölk), and a ticked item goes into the pantry as a tick on Shop does. A line pi can't place ticks nothing. Told in `log_receipt`'s description, `harness/AGENTS.md` and Shop's "Scan receipt" request (SPEC §5).
- `check_off` by a name on the list ticks that item though another name holds it ("mjölk" with kokosmjölk on the list was ambiguous).
- On a phone the list's rows are taller, with bigger names and tick boxes. Every row has an amount pill (… when it has none) that opens its sheet, where − and + change the amount a step (100 for g and ml, else 1) and a Save button sits in the field. A long-press no longer gives up when the finger wobbles a few pixels.

### A top-up for this month's AI budget (2026-11-29)

- The sponsor can add $10 at a time to this month's AI limit in Settings → AI ("Add $10 this month"), and take the last $10 back. The extra counts only in the month it was added (`households.ai_extra_usd`, `ai_extra_month`), so a busy month, like one spent redrawing pictures, never becomes the new normal. pi and Jev both check `Tore.Pi.limit_this_month/1`. Settings → AI shows the limit this month to everyone, and a refusal says who can add more.

### PDF receipts, and a scanner that stays lit (2026-11-24)

- A receipt can be a PDF, in the chat and from Shop's "Scan receipt". pi takes pictures, so the first five pages are made into JPEGs by poppler's `pdftoppm` (`Tore.Pdf`; `pkg install poppler-utils`). Without it, or with a PDF that won't open, Tore says so and suggests a photo. Chat uploads may be 10 MB, as Shop's.
- A PDF's bubble says "1 file", not "1 photo", also when the chat is opened again: the message tells pi how many files its pictures came from. The history names attachments in the person's language (it was English), and a photo sent with nothing written is "1 photo" once, not twice.
- The barcode scanner opens its camera again when it stops giving pictures: an iPhone ends or blanks a camera when Safari is left, the phone locks or another app takes it. The video's `muted` and `playsInline` are set as properties, which iOS goes by; where a video may only start from a tap the view asks for one; and the frame's ring lights only once pictures really arrive. After three tries in a row it says the camera can't be used.

### The chat on an iPhone (2026-11-24)

- What's written with a photo is sent with it. LiveView reads the form once the upload is done, and the box had been emptied for the next message by then, so Tore got the photo alone; the box's text now also goes in a field of its own (`sent`) as the message is sent.
- The page under the chat no longer scrolls. While the tray is open the page is locked (`html.tray-open`), the conversation always has a pixel to scroll so a drag bounces it instead of the page, and a drag on the tray's bars moves nothing.
- A chat opened while Tore answers waits for the rest of the answer (`Tore.Pi.busy?/2`). A phone back from the background mounts the chat again; it used to show the conversation as finished and drop what came after.
- A new chat gets its address (`?chat=<id>`) with its first message, so that same remount opens it again and not another empty one.
- A page change's cross-fade applies its patch a frame late; patches arriving meanwhile now wait behind it. Applied ahead of it they were undone, which could take the history off a chat just opened.
- What's being written survives a reconnect.

### Pictures load side by side (2026-11-23)

- Pictures are served by a signed link (`/images/pictures/<signature>/<key>`): an HMAC of the storage key under a secret derived from `secret_key_base`, checked without a session, a login or the database, then one read from storage. A link is the same every time, so the browser still keeps it a year. While a write held the one SQLite connection for a second, 16 tiles took 37 ms this way; through the database each failed. `/images/recipes/:id` stays, behind login, for what only knows a recipe's id.
- A picture's request reads only its key (one query), not the whole recipe with its tags, ingredients and parts: every tile on a page shares the one SQLite connection.
- A width not made yet is waited for at most 1.5 s, then the original is sent (kept five minutes) while the width is still made for the next look; one that can't be made (no vips, not a photo) is the original kept an hour. Widths are made one per CPU core at a time, each vips on one thread (`VIPS_CONCURRENCY=1`).
- Without vips, the original is sent straight away instead of queueing to find out.
- Pictures stored before widths existed get them by themselves, in the background, shortly after boot: one listing per picture finds what's missing, the original is read once, and it stops if storage is down.

### Pictures load once (2026-11-23)

- A recipe's picture URL carries its version (`?v=`, a hash of its storage key), so the browser keeps it for a year (`Cache-Control: immutable`) and a new picture is a new URL. An unversioned URL is revalidated, and a matching ETag is a 304 without reading storage.
- Pictures are served with the type the bytes really are (PNG, WebP or JPEG).
- Thumbnails load lazily and decode off the main thread; the hero on Today and an open recipe load first (`fetchpriority="high"`).
- Each screen gets a picture its size: 256px WebP for thumbnails, 720px for cards, and a 720/1440 `srcset` for the big ones, instead of the full generated image. libvips' `vipsthumbnail` makes each width once, kept beside the original (`<key>.w<width>.webp`): straight after a picture is drawn or fetched, and on first view for older ones. Without vips the original is served, cached an hour.
- A width asked for twice at once is made once. Only JPEG, PNG, WebP and GIF reach vips, with its other loaders blocked (`VIPS_BLOCK_UNTRUSTED`), and a run is killed after 20 s.
- Pantry: the schema comes before the functions that match its struct, so `Tore.Pantry.PantryItem` compiles.

### First deploy, and offers that change (2026-11-22)

- Tore runs on the NUC at tore.gustafrydholm.xyz. It listens on IPv4 (the jail has no IPv6), `pi-session` finds pi, node and jq under rc's short PATH, and pi reaches `/mcp` at 127.0.0.1, which force_ssl doesn't redirect.
- pi may read back a multi-page fetch (`get_search_content`), so a recipe index imports in one go.
- Chat: Tore's answers sit under its name alone, without the avatar.
- Erbjudanden: + works in every group, a folded group opened by hand stays open, and the app doesn't zoom.
- A store's latest read is its offers: a new price replaces the old, and an offer it stops listing is withdrawn (`withdrawn_on`, kept as price history).
- An item put on the list from an offer the store then withdraws asks on Shop whether to keep it (Behåll / Ta bort).

### Review fixes, and Jev learns new names (2026-11-21)

- Gone no longer slows the rhythm: a row Tore had stopped believing in (Today asks only about those) teaches nothing when it's gone.
- Taking back a tick on Today puts everything back as it was: the pantry row's amount and dates, and when the regular buy was last bought (`Tore.Shop.buy/4`, `take_back/3`).
- Jev learns a new name instead of a pi job: its section, how long it keeps, and whether it's one the household has, merged only when Jev is sure (≥ 0.65) and only among names one inside the other. pi's `learn` job matches products only.
- Pantry pictures don't crash for a household with no language yet, nor when a merge removes an ingredient mid-call.
- Names from the review: `Pantry.without_section/1`, `Lasts.icons/3`, `:cooking_from_hour`.

### Ready to deploy with pi (2026-11-21)

- The release carries `harness/pi-session` and `harness/AGENTS.md`, so the server runs pi from `/opt/tore/harness/pi-session`. pi 1.5.2 runs in the FreeBSD jail on Node 26; mirbad's `apps/tore` installs it (`install-pi.sh`) and names the env pi reads.
- OpenRouter's site URL defaults to tore.gustafrydholm.xyz, not the old scullion name.

### The pantry knows what's eaten (2026-11-20)

- What's eaten between meals (milk, bread, yoghurt) is believed eaten over time, with no one telling Tore: Jev judges once per ingredient how fast it goes, and your own buying rhythm takes over once Tore knows it. Pasta, spices and what's only for cooking no longer go unsure with age.
- Cooking takes its amounts off what's at home: 400 g of spaghetti from a 1 kg bag leaves 600 g (for the servings cooked; grams and kilos, decilitres and litres, pieces). Only what ran out is said to be out. Telling Tore you cooked something does the same, and on Hemma a tap on an amount says what's left.
- Today answers "can I start?" first: Everything's at home, or Shop first with what's missing, and up to three things Tore is unsure are still there, each with Finns/Slut right on the page. The Day, Collection and Servings rows are gone; the day, the time and when it's ready are one line.
- Slut teaches how fast it goes: milk gone three days after it was bought moves a weekly rhythm to five days, so it's believed eaten sooner and comes on the list sooner. Other things eaten between meals learn their own days the same way.
- Hemma shows a food picture per thing (Iconito Food, warm flat illustrations, plus tin, jar, salt, frozen, avocado, chili, ginger and crispbread drawn to match), picked by Jev in the same call that judges how fast it goes; until then a row has its category's. Pack photos from Open Food Facts and taking your own photo of a row are gone. Barcodes still name what's scanned.
- Something put away on Hemma whose name Tore knows from a recipe but hasn't sorted (Cheddar) is now sorted too, instead of staying in Skafferi. Hemma moves a row to where it belongs, and shows Jev's picture, as soon as that's learned, without a reload.
- Opening Hemma asks Jev about anything it hasn't judged yet (kept from before Jev was asked, or left by a failed call), and has anything without a section sorted, so it moves out of Skafferi; with nothing waiting it makes no call.
- Hemma's "what's left" field is wide enough for its hint.
- Today's Handla rows tick off as on Shop: bought means at home (and ticked on the week's list when it's there); tapping again undoes it. Cook now is always there tonight and, with something still to buy, opens Before you start to swap or cook anyway; "Byt ut" is gone.
- Pantry pictures fit Swedish names: each picture's description has its Swedish words too, and Jev is told the names' language and each ingredient's section (morot had salt, russin rice; now carrot and grapes).
- Medlemmar: the username field empties after someone is added, with the cursor left in it for the next.
- Settings has icons as the other pages do: a tinted duotone icon above each page's title (a brain on Saker Tore har lärt sig) and the same small on its row. Six Phosphor icons vendored (brain, coins, buildings, translate, circle-half, sign-out).
- Today's cover leads: taller (not a letterbox), with the day as a tag over the dish's name; under it the recipe page's facts row (Totalt/Klar/Portioner, "5 h" not "300 min") and its large pills.
- Ticks answer at once (drawn while the server saves, on Today and Shop alike), and an empty tick box has a ring that's 3:1 against any surface (it was 1.6:1 in the light theme).
- Settings → Things Tore has learned shows how full each part is as a small blue bar beside the number.
- Erbjudanden shows each store's logo, taken from the page Tore reads its offers from (the largest touch icon the site gives, else its largest icon), kept on the store and refreshed with each morning's read. The first letter stays until a store's page has been read.
- Today, tidied: what's missing is a "Handla" list in Shop's style, each with its picture (Jev picks pictures for tonight's ingredients too), with Byt ut on its head; what Tore is unsure of is the same, with Finns/Slut. No card, no icon twice, no ingredient list. "Ready by" shows only from 15:00 until the evening's over.
- Today is one column on a laptop too, read top to bottom: the dish, when, whether anything's needed first, the buttons, the note. The ingredients are folded under "Ingredienser (14)", since the recipe page has them.
- Today, Plan, Hemma and a recipe page are the same width on a laptop. On Today the photo opens the recipe (the ⋯ menu is gone), Cook now replaces "Everything's at home", and what's missing has Byt ut (what to use instead, or cook anyway) and Fråga (asks Tore, the question already typed) in place of Put on the list.

### Settings, Ask Tore on Today, recipes in the chat (2026-11-20)

- Settings is one grouped list (household, food, Tore, this device, account); each row shows what it's set to and opens its own page. Light, dark or the system's look is chosen there.
- Today has Ask Tore beside Cook now, opening the conversation about tonight's dish, as on its recipe page.
- A recipe Tore reads shows in the chat as its card, and a recipe's own chat has the recipe on top, so it's clear what Tore is looking at.
- Today's photo is a rounded card with a lighter shade behind the name, so light mode has no dark band against the white page.
- On a laptop, Today's photo has no shade, since the name sits beside it. Pointing at a recipe in the gallery shows Cook now, Put on the week, Ask Tore and the star. Gallery, list and new are icons.
- Things Tore has learned is one card per part, rows divided by hairlines, like the rest of Settings; an empty part isn't shown.
- A field on its own is sent with Enter, and removing anything is a trash can. A recipe link, a question for Tore and Shop's add line look like the chat's box, sent with the return icon in the field or Enter; Shop's line shows the scanner while it's empty.
- Every text field looks the same: blue while you type, green for a moment when saved, red with the reason under it when something's wrong. The household's name is sent with return, as in the chat.
- What screens ask Tore (importing a link, swaps before cooking) no longer lands in your chats, so the Tore tab opens on what you said there. Switching chats no longer replays the tray's opening.

### All AI through pi (2026-11-19)

- Tore talks to one agent, pi, for everything. Each person has their own conversation with it; the Tore tab, and asking about a day on Plan, tonight on Today or an item on Shop, all go to it. It acts through Tore's tools, and each change it makes shows a receipt with Undo.
- Photos go to the same conversation: pi reads a receipt, a recipe's pages, or a shelf or the fridge, and logs, saves or stocks what it sees, with the printed best-before date when it can read one.
- Tore writes no prompts of its own: everything AI is pi using Tore's tools, in your conversation or as a background job.
- A link on Recipes, a receipt photo on Shop and Check in the sheet before cooking go to your conversation with pi, which reads the page or photo and saves, logs or suggests swaps (`suggest_swaps`, which cook mode cooks with).
- pi can change a recipe and redraw its picture, with Undo. A new or changed recipe, or a meal put together from parts, gets its cook steps and picture from pi in the background; a meal's steps cook its parts together. A scanned pack's photo stays when pi learns what it is.
- The prep guide, learning new names and matching products to ingredients, guessing prices, and where the app opens with Today's note are background jobs for pi, each saved through a tool Tore checks.
- pi looks for two new dinners on the web every Thursday, before the coming week is planned.
- Gone: "Surprise me" on a day (the sheet asks pi instead), recipe variants, and a duplicate receipt is now caught by its store, date and total rather than the photo.
- The chat looks like Claude's: full screen on a laptop, your messages on the right, Tore's answers as text with its lists and bold shown as such, and a growing message box where Enter sends. Stop halts Tore mid-answer.
- On a laptop the chat sits beside the menu instead of covering it.
- The chat has several conversations: its title sits top left, named by pi after its first answer and yours to change, and beside it the list of your chats and New chat. Screens ask the one you used last. Conversations about a recipe stay with the recipe.
- On a laptop, sheets open as dialogs in the middle of the screen instead of rising from the bottom. A recipe's page has Ask Tore beside Cook now and Put on the week, and a dinner's name on Plan opens its recipe.
- A week's budget forecast never lands below what's already been paid towards it; the end-of-week verdict still compares with what the plan predicted.
- On a wide screen Veckobudget's eight weeks run the full width with spending and receipts side by side under them, and Shop's list runs in two columns.
- Erbjudanden sorts the offers for you: Jev, a small decision model, decides from what Tore knows of you (diet, meals, what you buy, your recipes) whether each is something you buy, might want, or isn't for you, each morning and when you add a store. What isn't for you is folded away at the foot. It gets better as receipts come in.
- A budget holds from a week on: raise it from week 41 and the weeks before keep theirs. Veckobudget's chart draws each week's budget, stepping where it changed, and pi can set one from any week.
- On a laptop the pages use the width: Today puts tonight's dinner beside its picture, Shop puts the month's spending beside the list, and Veckobudget lays the chart, where the money went and the receipts side by side.
- Chats can be found again: the list has a search field and shows what each chat was about, and asking Tore in a new chat for an earlier conversation ("the salmon thing from last week") opens it.
- After each answer pi suggests up to three things you might say next, as buttons above the box; an empty chat shows the kitchen's quick swaps there instead.
- A recipe page sits in the middle of the screen like the others, so the sheet before cooking lines up under it.
- ICA's offers come in again: ICA's firewall turned away everything but curl, so Tore fetches ICA pages with curl's user agent.
- A recipe page opens like Andy Cooks': name, times and buttons on the left, the whole picture on the right (first, on a phone).
- A store added on Erbjudanden is read straight away, and a toast says how many offers Tore found or that it couldn't read it.
- Importing a recipe from a link closes the sheet at once; a toast says when it's saved, or why it couldn't be.
- Recipe pictures are drawn by MAI-Image-2.6, which passes OpenRouter's zero-data-retention setting; FLUX.2 Pro doesn't.
- What Tore did in the chat ("Saved Laxpasta.") is written in the household's language, and without an OpenRouter key a picture says so instead of failing the request.
- Ask Tore on a recipe opens a conversation about that recipe, your own, which is still there when you come back to it.
- OpenRouter only draws recipe pictures now. Turning AI on means setting `TORE_PI_COMMAND`.

### Offers every morning (2026-11-20)

- Tore reads every store's offers each morning instead of only from Friday, so mid-week offers and a newly added store show the next day.
- A link to an ICA store's own page works as well as one to its offers.
- Recipe pictures are drawn by FLUX.2 Pro, and what each costs now counts toward the household's monthly AI budget (Settings shows it as Receptbilder).

### Budget forecast (2026-11-20)

- What a week will cost is now a ladder of forecasts, each worked out from what Tore knew at a moment, so any past week can be predicted as it stood on its Monday and every forecast scored against what was really paid.
- Above the open-days estimate: one that learns how the household's spend scales with its plan, one that follows a shop growing dearer week by week, one that learns which listed things actually get bought, and one that runs the week 2000 times.
- A forecast drives Veckobudget only once it beats the one below it over the last weeks and its range held about 80 % of the time. Then the page says "Veckan landar på 940–1 010 kr", and from the simulation "12 % risk att gå över budget". Everywhere else still uses the open-days estimate.
- Tore can ask over MCP what the week would cost with its plan changed (`what_if`); nothing is saved.
- No real history yet, so the page reads as before until about eight weeks of receipts exist.

### Optional lunches (2026-11-20)

- Any day can have a lunch, never by default: weekends, Swedish public holidays and days off offer a faint "+ Lunch" above the dinner on Plan, and any day's sheet adds one. A planned lunch is one quiet line.
- Days off are set by asking Tore ("vi är lediga v. 29"), and read "Fridag" under the date.
- A lunch's ingredients go on the list and its cost counts in the week's estimate; the typical dinner and open days stay dinners only. Erbjudanden's first group covers lunches.
- Today shows a planned lunch as one line under the day.
- Tore and MCP plan, clear, pin and size a lunch with `meal: "lunch"`; `set_days_off` is new. The weekly auto-plan plans no lunches.

### Erbjudanden (2026-11-20)

- A page of its own under Hushållet in the menu: what the week's offers save on things bought anyway, then the deals for this week's dinners and on what's usually bought, the rest folded.
- Each deal shows the store, how long it runs, the price over the regular one and, on a laptop, what it saves; + puts it on this week's list.
- The stores Tore reads offers from moved here from Settings, with each one's offers this week.

### Veckobudget (2026-11-19)

- A page of its own, from the menu and Plan's budget line: where the week lands against the budget, what's paid and left by the plan, the average week, eight weeks in one sage hue, the last four weeks by Shop's sections, and the receipts.
- The budget is changed on the page; Settings no longer has it.
- A receipt opens beside the page on a laptop, over it on a phone: its lines by section, each movable to another section, and the week it counts towards.
- A day with nothing planned now counts as a typical dinner in what the week is expected to cost, in past weeks too, so mid-week the number no longer reads low. The planner is told.
- Receipts logged over MCP carry a section per line.

### On a laptop: sidebar and recipe pages (2026-11-19)

- From 1024 px wide the tab bar becomes a sidebar that stays open: the tabs with Tore among them, this week, favourites, collections and the household's pages, with Settings alone at the foot.
- The phone menu opens on Ask Tore, under the household's name; Settings moves to its foot, and members and diet are reached inside Settings.
- A recipe opens as a full page beside it, with the ingredients next to the method. Recipes shows up to five pictures a row.
- The phone is unchanged.

### Meals put together from parts (2026-11-19)

- A dinner can be put together from other recipes: Entrecote med bearnaise from Bearnaise, Stekt entrecote, Pommes i airfryer and Tomatsallad. It follows its parts, so changing the bearnaise changes the meal.
- Its page links its parts and lists the ingredients under each; a part says which meals it's in.
- Cook mode writes one order that cooks the parts together, longest first, and writes it again when a part changes.
- The shopping list, At home, the budget and Done treat it as one dinner, with the parts' amounts added up.
- New recipe → Sätt ihop av andra recept picks the parts. Over MCP, `put_together` does the same after `save_recipe` has written any missing part.

### Fixes after trying it on the phone (2026-11-19)

- The dish's name is on its photograph on a recipe page and on Today.
- No scrollbars anywhere.
- Put on the week: another day moves the dish, the same day again takes it off; Undo sits on one line under the days.
- Done in cook mode stays in place: Close where Done was, Undo where the step buttons were.
- A name already on the shopping list isn't added again by Put on the list.
- Plan no longer shows an old run's card, or a question nothing can answer, when it opens.
- A swap replaces the whole word in a step ("vitlökspulver", not "vitlökspulveren").
- Today's note follows the clock when the fixed rule picked it, so the afternoon note shows without waiting an hour.
- Check in the sheet before cooking is as tall as the field next to it.
- At home says "On the list" from the start when everything missing is already on the list.
- In the Recipes gallery the name and time sit on the picture, like the recipe page.
- Plan has a Month view: a calendar with each day's dinner as a small picture; a day opens its week. Week / Month sit in one row with "Plan 4 days".
- Plan tags a dinner Cooked on the day Done was pressed; the servings line is gone from the rows.
- The open view (Gallery / List, Week / Month) is filled instead of underlined, and New has no plus, as in the mockup.
- Hemma: a page for what's at home, from the menu (with a count) and from the At home rows on Today and recipes. Grouped Kyl / Frukt & grönt / Frys / Skafferi, with Slut folded at the bottom. Each row says when it goes off ("Håller nog till lördag" when the date is a guess) or asks "Finns kvar?" when Tore isn't sure; Finns and Slut answer it in place. A line at the top puts things away.
- A pack scanned for the first time brings its front photo from Open Food Facts, which Hemma shows in place of the icon. Tore keeps the photo and serves it, so the phone never contacts Open Food Facts.
- Tap a picture on Hemma to take or pick a photo of it. The phone shrinks it first; it replaces the scanned photo or the icon, and a later scan leaves it alone.

### Cooking, start to finish (2026-11-19)

- A recipe has two actions, Cook now and Put on the week; Ask Tore and the star are in ⋯.
- Before you start: when Tore thinks something isn't at home, Cook now asks first. Tick what you do have, say what you'd use instead ("rödlök, gräddfil"), and Check asks once for all of it: a swap per missing thing, from what you said and the pantry only, with how to use it. Cook mode shows "rödlök i stället för gul lök". Nothing is saved.
- The same in the chat: "I don't have crème fraîche, I have gräddfil" gets the swaps on the card, and Cook now carries them.
- Done in cook mode uses up what the dinner took from the pantry (not the flour, spices or sauces), with Undo. Buying it again brings it back.
- After dinner, or from 21:00, Today is tomorrow: its dish, what to buy for it, and a line that tonight's was cooked.
- Today's one note, chosen by the home pick from notes code knows are true: buy what tomorrow needs, the list when you usually shop, an unplanned tomorrow.

### The Notion look (2026-11-18)

- Papper: ink on white, graphite when the phone is dark. The main action is ink; colour comes from photos and from tags that mean something (orange dinner, yellow baking, green sauces and done, blue assemblies and the week, red tonight or missing, purple leftovers, grey quiet). Buttons are soft rectangles.
- Phosphor icons in place of Heroicons and every emoji: regular in the chrome, fill for the current tab, duotone for pages and dishes. The Tore button is raised above the tab bar.
- Never a missing photo: a dish without a picture shows its icon on its collection's tint, the icon read from its name ("Laxpasta" is a fish). Recipes still without a picture get one drawn at night (`Tore.Recipes.draw_missing_pictures/0`, off in dev and test).
- The same top bar on every tab: the menu on the left, the page's ⋯ on the right. The menu is a drawer with the rest of the week, favourites, the collections with counts, the household's settings and Ask Tore. Today's gear is gone.
- Favourites: a recipe's ⋯ stars it; starred recipes lead Recipes and sit in the menu.
- Today is tonight's recipe page: cover, icon, title, properties (what's missing as red tags with Put on the list), Cook now, Something else, the ingredients.
- Plan is a list: one line with the dates and the money ("16–22 november · runt 575 av 900 kr"), each day's dish with status tags, "+ Ny middag" on open days.
- Recipes is a gallery grouped by collection (two to a row, 4:5 pictures), or a list; the choice is remembered. Search opens from the toolbar.
- Shop is a to-do page: one add line with the scanner at its end, sections as tinted tags that fold, square checkboxes, the basket folded at the bottom.

### Pages, collections, and a smarter kitchen (2026-11-17)

- Recipes are collections: 🍲 Dinner, 🥐 Baking, 🫙 Sauces & sides, 🥪 Assemblies. An import files itself. Only dinners go on the week; the rest are there to find and start.
- A recipe is a page: cover, then quiet properties (collection, time, servings, at home, source, last made). The servings stepper scales the amounts and carries into cook mode. Cook or Bake now, Put on the week (pick a day, Undo), Ask Tore.
- Every picture is drawn in one house style, so the library reads as one cookbook. `Tore.Recipes.restyle_images/0` redraws the existing ones (paid image calls; run by hand).
- Tab bar: names under the icons, a filled icon for where you are, no sparkles.
- Today's "Something else" offers three dinners with photos and why each fits; choosing one changes tonight, with Undo. "No dinner tonight" is one tap.
- Plan: "Plan the N open days" fills what's open, with the run's receipt and Undo. Day rows lead with the dish's photo.
- Shop: one add field at the top that reads "2 l mjölk"; Make the list from the week's dinners; ticking draws the check and folds the row into the basket; each item says which dinner it's for ("till tisdagens tacos").
- Tore: "can I bake cinnamon rolls with what I've got?" answers with what's missing, Bake now, and Put what's missing on the list. While it works it says what it's doing. Dinner suggestions are photo rows.
- Cook mode: a timer on any step with minutes, kept while you move on; a hand-written recipe's steps are written when it's saved.

### The list in your store's order, recipes from a link (2026-11-16)

- A new recipe starts from a link: + on Recipes opens a link field, Tore reads the page in and opens the recipe. Writing it in by hand is the way out underneath, and takes what was typed along.
- Share a link to Tore: `/recipes?url=…` (or `?text=…`) reads it in straight away. The app manifest puts Tore in Android's share sheet; on iPhone a Shortcut opens that address.
- Shop sections start in the order of a typical Swedish store (fruit and veg first, frozen last) and then follow the order you tick things off, once Tore has seen three trips. No model call.

### Weekly budget (2026-11-16)

- Tore knows what an ingredient costs: an offer running that week, the price paid on an earlier receipt, the usual price seen on an offer, or a guess. Every estimate says how much of it is real prices ("14 of 18 ingredients priced"). Offers and receipt lines are matched to ingredients once per product.
- Offers keep their real prices now: decimals, "3 för 40 kr" per item, the comparison price per kg or litre, and half a year of history. A failed fetch sends an alert.
- Set a weekly budget in Settings, or for one week in Capture ("plan next week, budget 2 000"). The planner aims at it, sees each recipe's cost, and plans once more when its own picks go over, keeping the cheaper plan. It never changes a dinner someone chose.
- The plan screen shows the week's estimate against the budget, and a day's alternatives show what they'd change ("−35 kr"). After the week it gives the verdict: what was spent against the budget and the estimate.
- Receipts count towards a week, a weekend shop towards the coming one; a tap on the receipt moves it. "We spent 1 900 this week" in Capture works without a receipt.
- The estimate learns: the average gap between paid and estimated over recent weeks is added to the next one.
- Basics: what the household buys every week beyond its dinners is learned from what gets ticked off and bought, or named in Capture ("we have cereal and milk for breakfast"). They're added to the list when due, and taking one off makes it come less often.
- From Friday Tore fetches offers once a day until the new week's appear, then plans the week; at the latest Sunday at 18:00.
- Over MCP: `set_budget`, `set_basics`, and `match_deals`, so a household without the server's model still gets offer prices. `get_context` shows both weeks' budget and estimate.
- Not yet tried on live ICA offers: the fetch gets a 403 (SPEC §8).

### Tore from your own Claude (2026-11-16)

- Tore is an MCP server at `/mcp`. Add it to Claude as a custom connector and sign in through Pocket ID; Claude then works on your active household, in its language.
- Claude can read the week, the list, the pantry, recipes, receipts and deals, and change the plan, the list, the pantry and the household memory. It can save a recipe or log a receipt it read from a page or a photo. Every change shows in the app at once and can be undone from either side.
- None of it uses the server's model, so a household without AI gets the whole loop on its own Claude plan.
- The `plan_week` prompt plans next week the way Tore's own planner does.
- Setup: `docs/guides/mcp.md`. Not yet tried against the deployed server, or from ChatGPT.

### Pantry rules and barcode scanning (2026-11-16)

- Ticking an item, adding one and making the list ask no model. Tore matches a name to its ingredient exactly, by name or by a name it has learned, and learns a new name once, afterwards, in one call: it either joins an ingredient Tore has (*mellanmjölk* is *mjölk*) or gets its own section and shelf life. Until then the item waits in "Other".
- Making the list leaves out what the pantry holds by ingredient, so a near miss stays on the list.
- Shop has a scanner: point the phone at what you unpack and each pack goes into the pantry, or is ticked off if it's still on the list, with Undo. A new barcode is looked up once in Open Food Facts and remembered with its pack size; one nobody knows asks for a name once.
- The `filter_pantry` and `classify_item` prompts are gone.

### One look across the screens (2026-11-15)

- Today, the recipe page and Cook mode share one layout: the photograph full-bleed and darkening into the page, the name on its foot, a row of pills with one saffron lamp, then the facts.
- Tapping a recipe carries its photograph from the grid to its page and back. A recipe opens at its own address (`/recipes?id=`), so Back closes it.
- Everything tappable answers a press; toasts rise above the tab bar and leave on their own; sheets rise from the bottom; content arrives a few items at a time. Reduced motion turns it all off.
- Plan reads like a calendar with today lit; Shop has a dill bar that fills as things go in the basket; Capture's own messages are ink so the send button stays the lamp; Settings is a stack of rounded cards.

### Fewer screens, a tab bar and a locked palette (2026-11-15)

- A tab bar at the bottom of every main screen replaces the chat bar and its ≡ menu: Today, Plan, Tore, Shop and Recipes. Tore, in the middle, opens the chat over the current screen and returns there. The quick swaps moved into the chat, above its input. Settings opens from a button on Today.
- Recipes from a link, a photo or the planner are saved straight away, and Undo in the chat deletes them again. The review page (`/review`, `/runs/:id`) and the review counts are gone.
- Spending moved under the shopping list: this month against last, the latest receipts, eating out, and "Scan receipt". The costs page and its typed receipt form are gone.
- Diet and allergies moved into Settings; `/cooking` is gone. The pantry page is gone too: Tore keeps the pantry, and the chat corrects it.
- The palette is locked: cast-iron greys tinted toward saffron (Gjutjärn, dark) and a warm white (Dagsljus, light), saffron 400 with black type as the one accent, dill for done (the shopping tick), lingon only for what can be lost. Contrast is checked in docs/specs/ui.md §4.3.

### The app opens where you need it

- `/` opens the screen the household most likely needs now, picked by a decision model (TypeSafe's Jev, `typesafe/jev-1.14`) and stored as the latest `:home_pick_run`. Opening the app never waits for it: a pick older than an hour, or older than a change since, starts a new one in the background for next time, at most once every ten minutes and never without AI. Below 0.6 confidence, or without AI, a fixed rule picks: a review waiting, the list on Saturday morning, next week's plan on Sunday evening, otherwise tonight.
- A new decision tier: `Tore.LLM.decide/4` asks typed questions through OpenRouter's Decisions API, through the same gate and cost records as every other call. `DECISIONS_MODEL` and `DECISIONS_URL` configure it.
- A chat bar at the bottom of every screen replaces the navigation bars and Today's review pill: up to three quick swaps, a chat box that opens Capture with what you typed, and a ≡ menu of every page with the reviews waiting.
- Capture can suggest the next steps for the bar with a `quick_swaps` tool. They're not stored; the next pick replaces them.
- Today moved from `/` to `/today`.
- Every calendar date comes from `Tore.Clock`, the server's local clock, instead of UTC, so the pick and every screen agree on the day after local midnight. Set `TZ` to the household's time zone.
- A new look, "Porslin": cobalt on porcelain white with saffron and lingonberry states, the device's own typeface, corners that follow hierarchy (sheets 20, cards 14, controls 10), hairlines instead of shadows, sentence-case section labels and no arrows on links. Today is tonight's dinner in large type. Plan rows show the whole dish name, Recipes is a compact list, and every page title sits on the page at one size. Recipes' "Get ideas" placeholder is gone.
- The screens are set like a weekly menu: one double cobalt "rim line" under each title, days, recipes and shopping items as lines on the page instead of rows in a card, weekdays and months written out, and Today's dish in the largest type under the date with one filled button. Plan lost its own command box (the chat bar and each day's sheet do that), the week's mode moved behind "Planning for: …", a shopping item is removed from its long-press sheet, and the menu leads with Today, Plan and Shop.
- Several photos sent in one message each get their reply; only the first one did before. A photo whose reading failed can be sent again instead of being called a duplicate, and a tool that fails inside Capture is no longer shown as a chat reply.
- Opening a day in Plan and closing it again writes nothing. Before, every close saved the day again, and a leftover day lost half its portions each time.
- A receipt photo is logged straight away, with Undo. The review step for receipts is gone: it depended on a check of line prices that the read-out never contained. Receipt photos are no longer stored, and the `tore-runs` bucket is gone.
- Removed the `ai_operations` log and the token and cost columns on runs; AI cost is recorded per feature in `llm_usage`. The receipts `image_path` column is gone. The dev database needs a reset.
- Capture, the planner and the capsules are handed the household's scope instead of rebuilding one from an id. Decimal coercion of model output lives in `Tore.Types.decimal/1`. Recipes' substitution and cook-mode answers no longer block the screen.
- Cook mode: a recipe opens as cards to step through at the stove (`/recipes/:id/cook`). The first card is what to take out; each step shows what it uses, with amounts, and how long it takes. "All steps" shows the whole recipe to peek ahead, and tapping a step goes there. The screen stays on, and a reload lands on the same card. An imported recipe uses the steps it was saved with; one written as running text gets its steps from the model once, and they're kept. This replaces the three-phase summary box that asked the model every time.
- The week's prep can be followed as the same cards ("Start prepping").
- Photos lead: Today opens with the dish's picture edge to edge, Recipes is a two-column picture grid, and Plan's pictures are larger. A recipe's menu has "New picture", and a picture that couldn't be made is logged with the reason instead of failing silently.
- Recipe pictures are generated with `bytedance-seed/seedream-5-0-pro` by default. Google's image endpoints keep prompts for abuse monitoring, so an OpenRouter account with a zero-data-retention guardrail rejects them.
- The dish's name sits on its photograph: on Today, on each card in Recipes, and at the top of a recipe, which now fills the phone screen. A recipe leads with what you can do (Start cooking, Missing something?, the original) as pills, then time and servings, then ingredients with amounts in their own column. Today also says when dinner would be on the table.
- A dark look ("natt") for phones set to dark; the light porcelain look is unchanged in colour. Buttons are pills.
- New colours: warm paper white with an ember accent in light, near-black with saffron in dark. Large photographs blur and fade into the page at the foot, and the dish's name stands on that fade. The double rim line is now one quiet hairline.
- Softer throughout: headlines at an app's size and weight rather than a poster's, charcoal and cream instead of black and white in dark, a quieter apricot accent, rounder corners, and lists gathered on soft rounded surfaces instead of ruled lines on the page.
- Every screen draws its colours from the design tokens: no raw Tailwind greys, blue, red, amber or `dark:` classes are left, and the undefined `--surface-raised` and `--ink` are gone. A `--danger-soft` token backs error notices.
- Shop no longer scrolls sideways on a phone: the add-item field can shrink.
- With AI off, checking off a shopping item adds it to the pantry again, keeping its name as written.
- Capture only sends a request it was opened with when the chat bar signed it for that person in the last minute, and it drops the request from the URL once sent.

### Run core and household memory

- A run is one row in a `runs` table, moved through its steps by a pure transition function. The event-sourced run aggregate, its Projector, `UndoPayload` and `RunReceipts` are gone. A kind of run implements `Tore.Harness.Kind` (propose, resolve, verify, review, apply), and `Tore.Harness.Runs` drives it.
- Undo is a list of steps captured when a run applies, and puts back what was there before, including a plan slot's recipe and pin, instead of clearing it. Building the shopping list is the one irreversible run.
- Household memory replaces insight synthesis: a bounded profile and notes, shared by the household, written by a weekly review and by Capture's new `memory` tool, readable and removable in Settings. Allergies stay in Preferences; memory refuses them.
- Every Capture write goes through a run with a verifier and, apart from building the shopping list, Undo: plan edits and eating out, the shopping list, the pantry, receipts, memory, and recipes from a link or photo, which now wait for review before they're saved. The deletes below are the exception.
- Capture refuses to change a pinned day.
- Simpler data: an eating-out day's place and amount live on the plan, and the `dining_out` table is gone. The database holds one pantry row per ingredient. Undoing a check-off leaves the pantry as it is.
- Capture can delete a recipe, a receipt or a shopping item when asked, straight away and without review.
- A receipt applies straight away with Undo, unless its lines don't add up to its total.
- Recipes keep their structured steps, a recipe that doesn't say how many it serves is taken to serve 4, and a recipe's Review link opens that recipe.
- Several migrations were edited in place. Reset the database.

### Several households

- Several households share one server. Every function that reads or writes a household's data takes a `%Tore.Scope{}`, and `Tore.Repo` raises on a household table queried without one, so a missed query crashes instead of leaking.
- Event streams, PubSub topics, storage keys and the image controllers carry the household, so nothing crosses households except deals.
- A first sign-in joins the households that added that Pocket ID username, or starts a household of its own, which picks its language once at `/welcome`.
- Settings: add a member by username, remove one or leave (not as the last member), rename the household, and switch between households when you're in two or more.
- Stores are shared and fetched once, however many households use them.
- AI is per household: a member with the `tore_ai` claim can let the household use their credits. `Tore.LLM` refuses calls without a sponsor or past the household's monthly limit, records spend per household, and the app says which refusal it was. The OpenRouter key is optional, also in dev.
- The planning and memory crons run per household, and only for households that can use AI and are under their limit.

### Pocket ID login

- Pocket ID is the only way to sign in. The 16-digit codes, the setup page, roles, the rate limiter and `argon2` are gone.
- Pocket ID decides who may sign in, through the groups on its client. A `tore_ai` claim marks who may use the server's LLM.
- Settings lists the members and has "Sign out", which also closes the app in other open tabs. Sessions last 90 days.
- A dev-only sign-in at `/dev/login` for working without Pocket ID.
- `docs/UI_SPEC.md` moved to `docs/specs/ui.md`, and `docs/LLM-NATIVE-FEATURES.md` to `docs/specs/llm-native-features.md`.

### Recipe proposals (plan 4)

- The planner can find recipe pages on the web, import one, or adapt a recipe from the catalog. Each becomes a proposal that a verifier checks and a person saves or discards on the run review page.
- LLM calls go through the `open_router` library instead of a hand-written adapter.

### Anticipation (plan 3)

- Long-press the tonight card or a grocery row for a sheet with a command scoped to it.
- `resolve_slot` resolves a slot from plain words, without the LLM.
- The ambient scan and its predictions also landed here, and were removed again in the trim.

### Trim

Everything now has to pass one test: does it change what Tore does next, without the household having to
maintain it? `SPEC.md` records this as a core rule, and each feature now has a status.

**Removed**

- The kiosk and device tokens, which nothing could issue, so the kiosk couldn't be used.
- Plan 3's predictions: the ambient scan, counter notes and their verifier, the 05:00 scan and the re-scan after edits. The long-press object sheets stay.
- The `/deals` page and the Coop stub. The planner reads deals, and stores moved to Settings.
- `/inbox`. Today's review pill opens the oldest pending review directly.
- The Saturday 18:30 prep job, whose result the page never looked up.
- Most of the cost page: tabs, charts, weekly bars and restaurant stats (1,104 lines down to 323).
- The unbuilt run kinds from `SPEC.md`.

**Changed**

- Receipts record cost only and never touch the pantry or the list, because a misread line would drop an item off the list.
- Shelf photos apply straight away with undo, and replace quantities.
- Eating out is a state of a day in the plan. It cancels any recipe, works on an empty day, and takes an optional place and amount.
- Stores are added by pasting a link, and the link picks the parser. Only https links on a parser's hosts get fetched.
- The household's language is chosen once at setup and then locked, and everything stored uses it.
- Prep is optional and on demand, through a "Prep this week" link on Plan.

**Added**

- Shelf life: the LLM guesses it per ingredient. It feeds belief, planning and the list, and a date set by hand teaches it.

**Fixed**

- The cost page no longer crashes when a background run finishes while it's open.
- Capture's replies, and 22 strings on other pages, appeared in English in a Swedish household. A test now fails on any empty or fuzzy Swedish string.
- Flaky database busy errors in tests, by using one connection.

### All-handlers Tiger-Style rename

The `Tore.Handlers.*Handler` family is retired — "handler" is filler; each
module now names what it does. Pure rename — suite unchanged at 483/0.

- Folded the context-backed handlers into their existing context modules:
  `RecipeHandler` → `Tore.Recipes`, `CostsHandler` → `Tore.Costs`,
  `PantryHandler` → `Tore.Pantry`, `DealsHandler` → `Tore.Deals`,
  `PrepHandler` → `Tore.Prep`. Their LLM/scraping/orchestration functions now
  sit beside the persistence and query functions they already called (the
  `Tore.Recipes` ↔ `RecipeHandler` cyclic dependency dissolves into local calls).
- `PlanningHandler` → `Tore.Planning` and `GroceriesHandler` → `Tore.Shop`:
  the bare context module is the imperative shell over the pure aggregate
  submodules (`*.Decider/.Events/.State/.Commands`), matching the `Tore.Recipes`
  pattern. The aggregate and its operations now share one name.
- `InsightsHandler` → `Tore.Insights` (no sibling context existed).
- `Tore.Costs.log_dining_out/1` is kept (live callers) with the folded `/2`
  beside it; the handler's `to_decimal` was folded as a distinct
  `receipt_to_decimal` because the pre-existing `Tore.Costs.to_decimal` coerces
  `nil → 0` while the receipt path must pass `nil` through — reusing it would
  have silently changed behavior. `lib/tore/handlers/` is removed.
- Follow-ups deferred to keep this pass a pure rename (not done here):
  consider making `Tore.Recipes.scrape_and_create/2` private now that its only
  caller is internal; add `@spec`s to the folded functions; add a comment on
  `Tore.Costs.receipt_to_decimal` documenting its nil-pass-through contract.

### Harness foundation

The event-sourced run harness — the load-bearing primitives for AI-driven
runs.

- `Tore.Harness.Run` aggregate: closed `Events`/`Commands` sum types (10 each),
  a six-variant `State` ADT enforced by `@enforce_keys`, and a pure
  `Decider` (`decide/2` + `evolve/2`).
- `Tore.Harness.Run` public surface: `load/1`, `next_stream_id/0`, and
  `append/3` (PubSub-broadcasting on the household topic).
- Closed `Artifact` behaviour + compile-time `Registry`, with the `PlanDiff`
  (events authoritative, `summarise/1` projection) and `RunSummary`
  (outcome + counts rollup) artifacts.
- `Tore.Harness.Orchestrator`: composes the Decider, owns persistence and
  artifacts, drives the planner command run.
- Per-household `Tore.Harness.Projector` (GenServer + ETS, replays open runs on
  boot) with its Registry and DynamicSupervisor.
- `Tore.LLM.PlannerAgent.run/4` refactored to a pure bounded tool-calling loop
  (no persistence, no correlation-id generation).
- `ai_operations`: `correlation_id` replaced with `run_stream_id` (irreversible
  migration).
- Web: `ReceiptLive` component (pattern-matched per `State` variant); `PlannerLive`
  consumes the Projector and renders the receipt, replacing the old
  `quick_reply` machinery.

### Real PlanDiff from tool outcomes

The receipt now reflects what the planner actually did, not a placeholder.

- `Tore.Harness.PlanDiffBuilder` reconstructs a real `PlanDiff` from the
  planner's successful tool calls (joining args to results by `tool_call_id`,
  keeping only successful action calls); the Orchestrator uses it instead of a
  hardcoded placeholder.
- New `PlanDiff` event types `RecipeSwapped` and `ServingsChanged` in the
  rollup; humanized `RunSummary`/`PlanDiff` change wording.
- Action tools require a `rationale` arg (flows into each diff event);
  `assign_recipe`/`swap_recipe` return the recipe label.
- `PlanningHandler.swap_slots/3`: a true atomic recipe swap (reads both slots
  before cross-assigning) — fixes a data-loss bug where the old move-based swap
  destroyed the target recipe.

### Named receipt lines + Swedish i18n

- The receipt's applied body renders one localized line per change, naming the
  recipe and day (from the `PlanDiff` rollup), e.g. "Bytte in Ugnsraggmunk på
  Lördag" / "Hoppade över Söndag".
- Plan-health badge localized via `{status, count}` + a view-side `gettext`
  helper (domain module stays web-free).
- Full Swedish translation pass: all remaining UI strings translated, 8 wrong
  fuzzy auto-matches corrected.
- Receipt component tests pinned to the `sv` locale so they assert what users
  actually see.

### Orchestrator error boundary

- `dispatch/2` is railway-oriented end to end with a typed error channel
  (`{:step_failed, term} | {:run_crashed, Exception.t}`): interior helpers
  thread `{:ok,_} | {:error,_}` (no more bare matches that raised), a
  `try/rescue` at the boundary converts any crash, and a best-effort tee records
  the run as `Failed` on any error — no dangling open runs.
- The receipt translates `failure_code` (machine-readable) instead of a baked
  message string; Swedish failure messages added.

### Verify-then-mutate planner + PlanVerifier

The planner is now verify-then-mutate, closing the load-bearing §A.5 atomicity
gap: the LLM proposes, a deterministic verifier decides, and a failure leaves
the plan genuinely unchanged.

- Planner action tools are pure: they propose plan changes against an in-memory
  working `Planning.State` via the existing `Planning.Decider` (preserving the
  model's mid-loop `:slot_empty`/`:not_pinned` feedback) and return the events
  they'd produce plus the evolved state — no persistence. `swap_recipe` reuses
  an extracted pure `PlanningHandler.swap_events/3`.
- `PlannerAgent` threads a `working_plan` through its loop and accumulates
  `plan_events`, returning both in its `loop_outcome`. The Orchestrator loads the
  plan into the agent context and persists the accumulated events exactly once,
  after the loop, via `PlanningHandler.apply_events/2`.
- `Tore.Harness.Verifier.PlanVerifier` — deterministic gate over the planner's
  `PlanDiff` (pinned slot unchanged, every assigned recipe has servings, skips
  are explicit, leftovers point to an earlier source meal, no banned/allergen/
  disliked ingredient). First failure wins. The repeat-window check is deferred
  (it needs a `repeat_window` household preference — a product decision; faking a
  default would be less correct than not checking).
- The Orchestrator gates the plan apply on the verifier: pass → apply + commit;
  fail → record the run as `Failed` with a structured `code` and an
  `{:edit_plan, slots}` repair action, applying nothing. A verifier failure is a
  successful dispatch of a failed run, not an infrastructure error.
- Web: the receipt renders a per-code, localized (en/sv) failure message and an
  "Edit the plan" link; the planner reads a `focus` query param and highlights
  the offending slot(s), completing the repair loop.

### Context capsules (§A.4)

The junk-drawer system prompt is replaced by typed, per-run-declared context
capsules — the model's standing context is now auditable ("what did the model
see?" = the run's capsule list), independently testable, and free of ambient
string concatenation.

- `Tore.Harness.Capsule` behaviour (`build/1` + `to_prompt/1`) and
  `Tore.Harness.Capsules.compose/2` — the only assembler; a capsule a run did
  not list is not in its prompt.
- Four capsules with a real consumer today, each a typed struct that fetches and
  summarises its own data (the compactness rule lives in the capsule):
  `HouseholdPreferencesCapsule`, `ActiveInsightsCapsule` (≤5),
  `WeekPlanCapsule` (typed per-day status), `PantryBeliefsCapsule`
  (names capped at 20 + a count).
- The planner run and the chat handler now declare their capsule list and
  compose it; the date and active week-mode stay as small inline framing. The
  planner's doubled role section (its own preamble plus the chat role text) is
  removed.
- `Tore.Chat.SystemPrompt.build/0` deleted — fully replaced by capsules.

### Weekly auto-planning (`:weekly_planning_run`, PlanMyWeek)

A headless harness run that fills the upcoming week's empty, unpinned dinner
slots, triggered by the Saturday cron.

- `:weekly_planning_run` reuses the planner's pure tool loop, the four context
  capsules, and `PlanVerifier`, via an extracted `run_planner_loop` helper shared
  with `:planner_command_run` (the planner clause is a behaviour-preserving
  refactor over the new `run_dispatch` + `run_planner_loop` helpers). Higher loop
  caps (10 round-trips / 25 action calls). Fills empty + unpinned slots only;
  pinned and assigned days are left untouched; the apply is atomic
  (verifier-gated).
- `PlanningHandler.plan_upcoming_week/0` is the cron entry; the Saturday 18:00
  Quantum job now targets the upcoming (next Mon–Sun) week via the harness. With
  no LiveView session the filled week surfaces through the Projector when the
  user next opens `/plan`; they edit individual slots with the existing modal.
- Removed the old one-shot `generate_plan` path — `PlanningHandler.generate_plan/3`,
  `Planning.Commands.GeneratePlan`, `Planning.Events.PlanGenerated` (whose evolve
  clobbered pins), the `@llm.generate_plan/1` callback + adapter impl, the
  `:generate_plan` SpendGuard entry, and the Prep page's "generate plan" button.
  The prep *guide* (`PrepHandler.generate_guide`) is independent and unchanged.
  The `feature_label("generate_plan")` Settings clause is kept — it labels
  historical `ai_operations` cost rows, not a live caller.

### Capture / Shop vocabulary rename

Aligned code with the SPEC's adopted UI vocabulary.

- `Tore.Chat.ChatHandler` → `Tore.Capture.Conversation` (`handle_text/2` →
  `reply/2`); `ChatLive`/`KioskChatLive` → `CaptureLive`/`KioskCaptureLive`;
  routes `/chat` → `/capture`, `/kiosk/chat` → `/kiosk/capture`. The dead
  `Tore.Chat.WeekContext` (superseded by `WeekPlanCapsule`) is deleted, retiring
  the `Tore.Chat` namespace.
- `Tore.Groceries` aggregate → `Tore.Shop`; `GroceryLive` → `ShopLive`; route
  `/groceries` → `/shop`; event-store stream key `grocery_list:` → `shop_list:`
  and the PubSub topic `grocery_list` → `shop_list`; nav label → "Shop"/"Inköp".
  The grocery-list aggregate and its surface now share one name.
- Kept: `Tore.Handlers.GroceriesHandler` (a Tiger-Style rename of the whole
  handler family is a separate spec) and the cross-feature grocery vocabulary
  (`GroceryDiff`, `GroceryVerifier`, `resolve_grocery_item`,
  `:grocery_reconciliation_run`, `:grocery_checkoff`) — those name the grocery
  domain concept used by other features, not the Shop surface.
- SPEC.md line 69 + module map updated to match (overriding the earlier "stream
  stays named groceries" note; safe pre-production with no persisted events).

### Fixed

- Event-store JSON round-trip downgraded atom/Decimal event fields on replay;
  `Run.load` now rehydrates them (`cost_usd` → Decimal; `phase`/`surface`/
  `step_kind` and `RunSummary` outcome/count keys → atoms via explicit closed
  maps, load-order independent to survive cold-boot Projector replay).
- `PlannerAgent` assigned a unique `step_index` per trace entry (was colliding,
  violating the `ai_operations` unique constraint) and coerces a float
  `cost_usd` from the LLM into a Decimal.
- Planner dispatch in `PlannerLive` clears the spinner and flashes on failure
  instead of hanging on a silent crash.
- `FailureRecorded` round-trip: `repair_action` is encoded as a map on write and
  decoded back to `{:edit_plan, slots}` via a literal map on read, and
  `failure_code` decodes via a literal map for the known verifier codes — both
  cold-boot safe (no `String.to_existing_atom`), so a fresh Projector boot can't
  downgrade a verifier code to a string the receipt would fail to match.
