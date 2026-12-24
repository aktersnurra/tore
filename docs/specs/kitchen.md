# Bordet: the app as one kitchen

What the kitchen on screen is, how it reads a recipe, and what goes between the page and the scene.
The look of the other pages is in `ui.md`.

Chosen 2026-12-24 from three directions, after two quieter redesigns were turned down as linear and
plain. The prototype is the "Bordet, a kitchen for Tore" artifact.

## What it is

One kitchen seen from above. Nothing scrolls. You lean in over a thing to do something with it, and
lean back to the table.

```md
Wall     — what Tore has to say, in a bubble; the shelf with what's at home
Table    — seven plates: tonight in the middle, the next six days around it
Counter  — the shopping bag, the recipe book and the frying pan
Stove    — below the table; a dinner is cooked there, one step at a time
```

| Thing | Leaning in |
|---|---|
| A plate | the dish, what it takes and what isn't at home; Cook, Something else, Eat out, Clear |
| A plate, dragged | trades places with the day it's dropped on; Ångra in the bubble |
| The shelf | the cupboard: fridge, greens, pantry, freezer; a thing in it can be put in the pan or said to be finished |
| The bag | the list on the counter; a tap tosses a thing in the bag |
| The recipe book | every dish as a plate; pick one, then the day it's for |
| The frying pan | put things from the shelf in it, and it offers dishes that use them. Ranked, no model |
| "Säg till Tore" | asks pi; the table changes through its tools, and its words come in the bubble |

It is another view of the same plan, pantry and list as Plan, Hemma and Shop, and stores nothing of
its own but two columns on the recipe.

Rules:

- **One thing is big.** The table, the plate you leaned in over, or the step you're on.
- **Only the gear the step needs is out.** What's cooking on its own stays in sight with its clock.
- **Buttons don't move.** The next step's button takes the last one's place; Ångra is in the bubble.
- **Food may move, chrome may not.** What simmers turns slowly; nothing else moves on its own.
- **No emoji and no generated pictures.** Food and dishes are drawn as shapes.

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

Recipes from before this get theirs with `Tore.Recipes.finish_missing_moves/0`, run by hand: each is
a paid pi job.

## A dish as a drawing

`Tore.Recipes.Drawing`, `recipes.drawing`: SVG pi writes by hand (`draw_dish`), the finished dish
from above in a box of -100 -100 200 200. Its parts are `<g id>`s in `<defs>`; a part with `data-heat` can
be shown raw, done and browned. Only shapes and hex colours are let in, and the file is served on its own
with a policy that lets it run nothing (`/images/drawings/:id`).

A plate shows the drawing, else the photo, else an icon of what the dish is (`<.plate>`).

## Heat

`assets/js/kitchen/heat.js`. Each kind of food goes through its own stops, raw to burnt (meat, mince,
fish, onion, potato, dough, cheese, egg, …), and the clock moves it along them. The scale under the pan
says where it should be by now and where it's meant to end. When yours looks different, drag the
plate to where it is: the clock follows, and the phone remembers that the stove is stronger or weaker.

## Everything ready at once

`assets/js/kitchen/plan.js`. The dinner and its sides are woven backwards from when you eat: one cook,
two hands, one oven, as few gaps as possible. The plate says when to start. While something looks after
itself, the next dish's step comes up and every clock stays in sight. Late, early and paused all move
the rest along.

The simple sides (`sides.js`) are cooked from the same moves; what they take is in
`Tore.Kitchen.sides/0`. A dinner on the stove is kept on the phone for six hours, so a locked screen or a
visit to Shop doesn't lose it.

## The page and the scene

`ToreWeb.KitchenLive` renders one element and never touches what's in it (`phx-update="ignore"`). The
hook (`assets/js/kitchen_hook.js`) loads `assets/js/kitchen/index.js` the first time it's needed.

- **Down**, as JSON in the element's data: `scene` (days, shelf, bag, what the sides lack), `dishes`,
  `lay` (a dish come to be cooked from its own page) and `said` (pi's words, that it's working, or what
  went wrong). `Tore.Kitchen` makes them; a change anywhere sends new ones.
- **Up**, as events with a reply: `swap serve clear choices rack take pan tick add_items add_line have
  still_there gone cooked undo tell`. Each goes through the same commands as the other pages. `undo` takes
  back the last.
- The scene never decides anything that is kept. It moves the plate at once and puts it back when the
  answer is no.

`/today` is the table; `/recipes/:id/cook` is the table with that dish laid, planned or not.
`/recipes/:id/cards` has the same steps as plain cards, for a screen reader or a recipe the stove
reads badly, from the recipe's ⋯.

## Not yet

- The words at the stove are Swedish only, whatever the household's language.
- Only what pi wrote moves for looks right at every step; derived moves are plainer.
- No camera: "does it look like this?" is answered by hand.
