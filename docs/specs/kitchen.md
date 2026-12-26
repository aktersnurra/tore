# Bordet: the app as one kitchen

What the kitchen on screen is, how it reads a recipe, and what goes between the page and the scene.
The look of the other pages is in `ui.md`.

Chosen 2026-12-24 from three directions, after two quieter redesigns were turned down as linear and
plain. The prototype is the "Bordet, a kitchen for Tore" artifact.

## What it is

One kitchen seen from above. Nothing scrolls, save a very long shopping list. You lean in over a thing to do something with it, and
lean back to the table.

```md
Wall     — what Tore has to say, in a bubble; an open cupboard with what's at home
Pantry   — above the wall: the fridge, the freezer, the cupboard and the crates, doors open
Shop     — to the left of the table: a stall with what's on the list on its shelves
Table    — seven plates: tonight in the middle, the next six days around it. A lunch has a small
           plate beside its day's dinner; what's baked has a cake stand beside the table
Counter  — the shopping bag, the recipe book and the frying pan
Stove    — below the table; a dinner is cooked there, one step at a time
```

| Thing | Leaning in |
|---|---|
| A plate | the dish, what it takes and what isn't at home; Cook, Something else, Eat out, Clear |
| A plate, dragged | trades places with the day it's dropped on, or becomes a day's lunch; Ångra in the bubble |
| The cake stand | what's baked, and the day it's for; Bake, Another day, Something else, Remove |
| The cupboard | the pantry (below); the cupboard itself holds what goes off soonest. It's the same wood as in the pantry, and on a desk its doors stand open against the wall. "slut?" is on what's probably run out |
| The bag | the shop (below); the bag itself says how much there is to buy |
| The recipe book | every dish as a plate; pick one, then the day it's for |
| The frying pan | put things from the cupboard in it, and it offers dishes that use them. Ranked, no model |
| "Säg till Tore" | asks pi; the table changes through its tools, and its words come in the bubble |

It is another view of the same plan, pantry and list as Plan, Hemma and Shop, and stores nothing of
its own but two columns on the recipe.

**On a desk** (from 1024 px wide, `--rail` in `kitchen.css`, `desk` in `core.js`) what a phone has to open lies open
beside the table (`assets/js/kitchen/desk.js`):

- The list is taped to the front of the bag, with a line to write on. What you write is answered in the bubble, with
  Ångra.
- The recipe book lies open, starred dinners first and those already on the table last. That order is made when the
  page opens and then stands; a dish that gets a day is dimmed and marked with it. Drag a dish from the book straight
  to its day, or tap it and then the day.
- The shelves and the shop fill the wall. The bag stands beside the stall, where what you tick is seen landing.
- At the stove the step is on a card to the left, the plan to the right, and the stove between them. Tore stays on his
  bit of counter, so you can ask while you cook. On a phone his face by the step brings up the line to him, over the
  stove's buttons, and it goes again when he has answered.
- A thing's note at home opens beside it.

Rules:

- **One thing is big.** The table, the plate you leaned in over, or the step you're on.
- **Only the gear the step needs is out.** What's cooking on its own stays in sight with its clock.
- **Buttons don't move.** The next step's button takes the last one's place; Ångra is in the bubble.
- **Food may move, chrome may not.** What simmers turns slowly; nothing else moves on its own.
- **No emoji and no generated pictures.** Food and dishes are drawn as shapes.

While a dinner is on the stove its food lies in the frying pan on the counter, and the pan is the way back to it
("Fortsätt laga"). The table on the shelf (and on the phone's counter) has a steaming pan on it, on every
page (`assets/js/cooking.js`).

A dinner that has been cooked says when, and "uppäten" once it has been eaten: the recipe, cooking it again and
another dish are what's left to do. What it took is used up, so it's never said to be missing.

A dinner made ahead, or left from another day, stands under a **glass dome** until its day (`leftover` on the slot). Its button is **Värm**: the stove gets a dish of its own (`T.warming`), the finished food back in the pan or the oven until it's hot, and only a side made with it takes anything from the shelf (`warmed` on `cooked`).
It gets there by being cooked early (a lunch, or a second dinner when today's is eaten), or by "Rester till" on Plan.
Nothing is bought for it, and leaned in over it's to be heated and not cooked.

A dinner cooked on another day than its own moves to today, trading places with what today had; a lunch or a second
dinner keeps its day (`Planning.bring_to/3`).

When what Tore says ends with a yes or no question, the answers are two buttons.

## Dinner, lunch and baking

A place on the plan is a day and what it's for: `:dinner`, `:lunch` or `:bake` (`Planning.place`,
slot keys `sat_dinner`, `sat_lunch`, `sat_bake`). The scene names them after the date:
`2026-12-26`, `2026-12-26-lunch`, `2026-12-26-bake`.

- **Lunch** is a small plate with a yellow rim. Weekends, holidays and days off have one set out,
  empty, while there's still time for it. On any other day it comes with "Lunch också" on the
  dinner, or when a dish is being carried or moved, since lunch may be where it goes.
- **Buns are nobody's dinner.** Recipes of the type `:baking` go on the cake stand, never on a plate,
  and the dinner that day stays. The stand holds the next free day until something is baked. It isn't
  eaten at a time, so its plan ends when it's ready ("Klart"), as soon as it can be.
- A dish moves between a dinner and a lunch. Something baked only moves between days.
- Eating out and skipping are a dinner's alone; a lunch or a bake is removed.
- A bake counts on the list, last of its day, and in the week's expected cost. The weekly plan and
  Plan's empty days never suggest one.

## Tore

He stands behind the line you tell him things on (`ToreWeb.Things.tore/1`, `walk.css`), up at the table and looking over
the edge of the counter everywhere else. What he does is always about something: he leans in and reads along while you
write, looks up and drums his fingers while pi works, says the answer and nods, looks sorry when it went wrong, and
sleeps from eleven to five until you touch him. The kitchen tells him how with `tore:mood`. Touching him is touching the
line. What he says comes in the bubble, on the wall or on a desk beside him, as
words without their markdown. In an empty chat he stands at a piece of the counter instead: there
is one Tore on a page.

## Rooms

The shelves and the shop are rooms beside the table, and the one way in to both: `/today?at=home` and `/today?at=shop`,
from the counter, the drawer, a recipe and the app's first page. From the table you walk there with no page fetched, and
the address follows (`assets/js/kitchen_hook.js`): a reload stays in the room, and the browser's back is the table.

- **Bordet** goes back to the table. On a desk that's the plate on the app's shelf, which marks the room you're in.
- **Lista** shows the same things as a plain list (`/pantry`, `/shop`), where they're added to and changed, with ‹ back.
- From another page the room comes in the way it lies, and its thing comes along (`walk.js`): the bag lands as the bag you
  pack, the jars grow into the shelves.

## The pantry

You look up from the table and the doors swing open (`assets/js/kitchen/pantry.js`). Everything at
home is on its shelf, as few across as there's room for, and never so many that a name can't be read.

- **More than fits** goes on more shelves further down. The last shelf you see is cut in half and a tag
  says how many are below, as in the shop. What goes off first is in front. On a phone you lean in and
  pull the shelves past with a finger (sideways lifts a thing out instead); on a wide screen the wheel or
  the tag does it where you stand.
- **A thing keeps its place while you're there.** What's taken out leaves a gap. In a cabinet that rolls, what
  you carry in goes where you let go of it.

- **Every package is a thing of its own** (SPEC §4): two packs of chicken lie side by side with
  their weights in place of the name, each with its own date. What's counted, and greens, is one pile.
- **Dates** are tags: red today and tomorrow, yellow for two and three days. Past its last day food
  droops, past its date it has flies. "5 att äta först" dims the rest and offers to find a dish of it;
  what is already past its date is left for you to judge, and Tore offers to look at it, never to cook it.
- **Drag** a thing to the pan (find a dish with it), to the bag (buy another) or to another place.
  What that does is said while it's held: into the freezer it keeps three months, out of it two days
  (`Tore.Pantry.move/3`). The camera leans back while you carry.
- **Tap** it for the same as buttons, and Finished. Tap a cabinet to lean in and read the names.
- Undo takes the greeting's place at the top, for the last thing done.

## The shop

`assets/js/kitchen/shop.js`. What's on the list stands on a stall's shelves, in the order the household walks its
store (`Tore.Shop.Walk`), each with its label on the shelf's edge.

- **A tap** puts a thing in the bag: it's ticked on the list and put away at home. Its label stays, crossed out, so
  nothing moves under your finger. **A tap on the label, on the bag, or on Ångra** takes it out again. The last thing in
  sticks up out of the bag, so you see what the bag gives back.
- **A department's sign** hangs over its first thing, in the tint it has on the list.
- **Everything is in sight at once**, as big as there's room for: three across on a phone, four when there are more. A
  list that still doesn't fit is the one thing in the kitchen that scrolls: the last shelf is cut in half, and a tag
  says how many are further down.
- **A name is read whole.** A long one gets smaller letters, then two lines.
- What's written in the line goes on the last shelf.
- **A price tag** hangs on what's on offer at the household's stores (`Tore.Deals.on_offer/2`), with the store's name
  when there are several.
- **The slip in the till** says what the week has cost of its budget. Pulled out it says where the week lands and what
  the month has cost (`Tore.Kitchen.till/1`, asked for only then: it prices the week's plan), and leads to a receipt's
  photo, the offers and Veckobudget. What Tore says of a receipt comes on the line over the stall.
- **Skanna** opens the barcode scanner (`/shop?scan=1`); shutting it is back at the stall.

## A recipe as moves

`Tore.Recipes.Moves`. A recipe is a list of parts, one per component, each a list of steps:

```json
{"name": "Salsan", "steps": [
  {"do": "chop", "food": ["mango", "chili"], "to": "bowl", "text": "Tärna mangon och chilin.", "how": "1 mango"},
  {"do": "wait", "to": "pot", "text": "Koka riset.", "min": 12, "bg": true}
]}
```

| Move | What happens |
|---|---|
| `chop` | cut on the board, then into `to` |
| `drop` | whole foods into `to` |
| `pour` | poured or sprinkled into `to`; `color` when the picture's own is wrong |
| `flip` | fried and turned in a pan, pot or grill |
| `mix` | what's in `to` is whisked, stirred, mashed or fried |
| `wait` | what's in `to` simmers, rests or marinates for `min` |
| `tip` | all of `from` into `to`; `keep` leaves the liquid behind |
| `drain` | the liquid is poured away |
| `roll` | worked by hand on the counter |
| `layer` | `food` in order into `to`, `times` rounds |
| `bake` | `to` is in the oven for `min` |
| `show` | the words alone, for what no move fits |

Gear: `pan pot saucepan grill bowl dish plate`, and `pan2 pot2 saucepan2 bowl2 dish2`. `bg` means the
cook does the next steps meanwhile. `text` is at most 110 characters and `how`, with the amounts, 60.

- **pi writes them** in the `finish_recipe` job (`save_moves`; how, in `harness/tasks/finish_recipe.md`).
  They go when the recipe's steps or ingredients change.
- **Without them the recipe still cooks**: `Moves.derive/2` reads the steps' verbs, in Swedish or
  English, with no model. A verb it doesn't know becomes `show`, so no step is lost.
- **Servings** scale the amounts in `how`, never the numbers in `text`.

Recipes from before this get theirs, and their drawing, from the person's own Claude over MCP, on their own
plan: `recipes_to_finish` gives what's left and the job's own instructions.

## A dish as a drawing

`Tore.Recipes.Drawing`, `recipes.drawing`: SVG pi writes by hand (`draw_dish`), the finished dish
from above in a box of -100 -100 200 200. Its parts are `<g id>`s in `<defs>`; a part with `data-heat` can
be shown raw, done and browned. Only shapes and hex colours are let in, and the file is served on its own
with a policy that lets it run nothing (`/images/drawings/:id`).

## The picture bank

`Tore.PictureBank`: what's been drawn, shared by every household, so a thing is drawn once and looks the
same everywhere. The AI reads it before drawing (`picture_bank`).

- **Pieces** are what a dish is put together from and what falls in the pan: those in `library.js`, which the
  server reads too, and every new one a dish has been drawn with since. A drawing names a piece it doesn't
  define, and Tore puts it in on saving, so a saved drawing holds everything it uses.
- **Foods** are things as they're kept, for shelves, lists and a recipe's moves: the app's own
  (`Tore.Pantry.Icons`), and those drawn when no picture fitted (`draw_food`), at the same path,
  `/images/food/<name>.svg`. A food's drawing may hold the piece it becomes when cut.
- **Which food a name gets** is read from its words, with no model (`Tore.Pantry.PictureWords`): the last part of a
  compound says what it is ("vitlöksbaguetter" is a baguette), what comes before "med" or "från" says more than what
  comes after, and what a thing has been made into (juice, sauce, bread) more than what it's of or tastes of. Only a name
  whose words say nothing is Jev's to pick for, and only one with nothing fitting is drawn. A picture drawn for a thing
  goes before its words.
- **A food's kind** is what the stove cooks it as (`Icons.kind/1`): there's a red onion on the shelf, and it's cut and
  browned as onion. So a new picture needs no moves, pieces or heat of its own; `Moves` and the scene know kinds only,
  and a dish's part has both (`parts` in `Tore.Kitchen.dish/4`).
- The first of a name stays. Only the picture and a plain name are kept, never whose it was.

## Plates and photos

A plate shows the drawing, else the photo, else an icon of what the dish is (`<.plate>`). No photo is
ever made: a recipe keeps the one from its page, and those drawn before 2026-12-26. A dish whose drawing isn't
right is drawn again when someone asks Tore.

## Heat

`assets/js/kitchen/heat.js`. Each kind of food goes through its own stops, raw to burnt (meat, mince,
fish, onion, potato, dough, cheese, egg, …), and the clock moves it along them. The scale under the pan
says where it should be by now and where it's meant to end. When yours looks different, drag the
plate to where it is: the clock follows, and the phone remembers that the stove is stronger or weaker.

## Small true things

What makes the stove worth watching: food does what it really does, driven by the clock and the heat,
never by a loop of its own. The user's words about the first one, dough that rises: "More of em!"

| Food | What it does |
|---|---|
| Dough | rises under its cloth; poke it and the dent comes back, slower the more it has risen |
| Butter | slides, melts, foams, then settles and browns |
| Leaves, mushrooms | slump one by one; let go of water, which boils off before they brown |
| Shrimp, bacon, meat | curl, ripple, draw together |
| Rice, lentils, pasta | swell; rice drinks its water, sticks of pasta go soft |
| Water, sauce | still, small bubbles, a rolling boil; a sauce sinks and leaves a ring |
| Egg, pancake, cream | sets from the edge in; bubbles open on top before it's turned; ridges, then peaks |
| Gratin, buns | bubbles at the edges and browns in spots; swell first, then colour |
| A lid | glass, when the step says so; rattles, and slides off when the clock is done |

Bending is `FORM` in `heat.js`, liquids are `surface()` in `kitchen.js`. A new one must tell the cook
something (it's boiling, it's done), start from the step's own clock, and land in the right state after a jump
or a reload. With reduced motion the end states and colours stay and the movement goes.

The rest of the kitchen follows the day too:

- **The light is the light outside** (`light.js`). The sun comes in through the window, under the plates and never
  over the food, moves across the table with the hours, and is low and golden at the ends of the day. When it has
  set, the lamp over the table is on. It's reckoned from the date and the phone's clock at Stockholm's latitude, so
  an afternoon in December is dark. In the evening the walls dim, the lamp lights a circle around the table, and the
  fridge glows when its door is open. `light.js` says how far gone the day is in `--evening`, 0 to 1, for every page.
- **A cooked dinner steams on the table** for as long as it takes to eat it (40 minutes). After that its plate holds a
  smear in the dish's own colours, crumbs, and the fork and knife side by side.

## Everything ready at once

`assets/js/kitchen/plan.js`. The dinner and its sides are woven backwards from when you eat: one cook,
two hands, one oven, as few gaps as possible. The plate says when to start. While something looks after
itself, the next dish's step comes up and every clock stays in sight. Late, early and paused all move
the rest along.

When nothing needs you there's a break: "Paus till 18:15.", with what comes next beneath it. It shows what's on the
stove or in the oven and nothing else, no pictures of what to do meanwhile. Before the first step it says when to
begin, and what that step needs stands ready.

A part waits for the gear it uses, and for a part its words name: "Bred på fyllningen" comes after the
part called Fyllning, though the step doesn't say which bowl it's in (the bowl is then `with`).

The simple sides (`sides.js`) are cooked from the same moves; what they take is in
`@sides` in `Tore.Kitchen`. A dinner on the stove is kept on the phone for six hours, so a locked screen or a
visit to Shop doesn't lose it. Back at the table a line says it's there, in place of what Tore greets you
with; when he has something else to say, only its clock stays.

## The page and the scene

`ToreWeb.KitchenLive` renders one element and never touches what's in it (`phx-update="ignore"`). The
hook (`assets/js/kitchen_hook.js`) loads `assets/js/kitchen/index.js` the first time it's needed.

- **Down**, as JSON in the element's data: `scene` (days, bakes, shelf, bag, the week's money, what the sides lack), `dishes`,
  `lay` (a dish come to be cooked from its own page) and `said` (pi's words, that it's working, or what
  went wrong). `Tore.Kitchen` makes them; a change anywhere sends new ones.
- **Up**, as events with a reply: `swap serve clear choices rack take pan tick add_items add_line have
  still_there gone move cooked undo tell`. Each goes through the same commands as the other pages. `undo` takes
  back the last.
- The scene never decides anything that is kept. It moves the plate at once and puts it back when the
  answer is no.

`/today` is the table; `/recipes/:id/cook` is the table with that dish laid, planned or not.
`/recipes/:id/cards` has the same steps as plain cards, for a screen reader or a recipe the stove
reads badly, from "Stegen som kort" by the recipe's method.

## Not yet

- The words at the stove are Swedish only, whatever the household's language.
- Only what pi wrote moves for looks right at every step; derived moves are plainer.
- No camera: "does it look like this?" is answered by hand.
