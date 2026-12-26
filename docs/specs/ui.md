It assumes Tore is **not** a CRUD planner with AI bolted on. It is a **kitchen where the work is mostly done**: the plan is already there, the grocery list is reliable, and the AI is visible only when useful. That lines up with your current product philosophy: good guesses, easy corrections, no nags, and the grocery list as reliability anchor.

---

# Tore UI/UX Spec

## 1. Product feel

Tore should feel like:

> **A kitchen you want to be in.**

The app is one drawn kitchen seen from above (`kitchen.md`), chosen by the household on 2026-12-24 after two quieter
redesigns were turned down as linear and plain. You move things rather than fill in lists: a plate to another day,
chicken to the freezer, milk into the bag. When in doubt between a list and a thing that moves, build the thing.

Not a chatbot.
Not a spreadsheet.
Not a column of rows with a nicer font.
Not emoji or generated photos.

```md
Playful, not noisy.
Alive, not restless: what moves answers a touch or says something true.
Bright, not loud.
Intelligent, not chatty.
Predictable: buttons don't move, and everything can be undone.
```

The UX foundation is aligned with established usability guidance: users need system status, real-world language, undo/control, consistency, error prevention, recognition over recall, flexibility for power users, and aesthetic/minimal design. ([Nielsen Norman Group][1]) AI-specific UX also needs careful expectation-setting, graceful failure, learning over time, and user control, because AI systems behave probabilistically and change over time. ([Microsoft][2])

---

## 2. Core UX principles

### 2.1 One surface, one job

Every screen must have one primary job.

```md
Home      → What matters tonight?
Plan      → What should the week look like?
Shop      → What do we need to buy?
Capture   → What can Tore understand from text/photo?
Cook      → What do I do right now?
Settings  → What does Tore know and how does it behave?
```

A screen fails review if it has more than one dominant action.

### 2.2 Agentic, but never mysterious

Tore may act proactively, but every agentic change must have:

```md
What changed
Why it changed
Undo
Optional detail
```

Default state:

```md
Tore adjusted the week
3 meals updated · grocery list refreshed

[Undo] [See changes]
```

Expanded state:

```md
Changed
- Tuesday: Salmon pasta → Pork skewers
- Friday: Empty → Leftovers from Wednesday
- Grocery list: + pork loin, + cucumber, - salmon

Why
- Pork matched this week's ICA deal
- Friday is often skipped unless it is leftovers
- Wednesday recipe scales well to two meals
```

This follows the same logic as good system-status and user-control design: the system can act, but users must understand outcomes and retain control. ([Nielsen Norman Group][1])

### 2.3 Surface intelligence inline, never as notifications

Ambient intelligence appears only where it helps:

```md
Home:      "Use the yoghurt before Friday?"
Plan:      "Thursday is fragile. Make it leftovers?"
Shop:      "This list changed after Tuesday's swap."
```

No push notifications. No nags. No streaks. Your current spec already requires proactive intelligence to appear inline and explicitly forbids interruption. 

Plan 3 built predictions on Today, the plan slot sheet, Shop and the Capture tray. They were removed on 2026-11-08 (SPEC.md §3).

### 2.4 The user never has to maintain the machine

The UI must not ask the user to manage pantry, maintain datasets, rate meals, or explain every skip.

Tore learns from behavior. It should infer gently, expose memory when useful, and allow correction. This matches the current spec’s event-stream learning model and its rule that there is no rating UI or “how was dinner?” prompt. 

### 2.5 Chat is a capture surface, not the app

Chat exists, but it should not become the main UI.

The app’s best interactions should be:

```md
Tap
Swipe
Inline command
Camera capture
Undo
```

Chat is for ambiguous input, photos, and complex commands. The main product should remain visual and direct.

---

## 3. Information architecture

### 3.1 Where the app opens, the bar and the drawer

Opening the app (`/`) lands on the screen the household most likely needs now, picked
ahead of time by a decision model and stored (`SPEC.md` §Interfaces): the table at five,
the list on Saturday morning, next week's plan on Sunday evening. The pick is never
computed while someone waits. Without AI, a fixed rule picks.

The first screen is **the table** (`kitchen.md`): the week, the shelf, the shopping bag, the
recipe book and the stove in one kitchen. The other pages are places you go from there.

The phone and the desk each have a layout of their own (2026-12-25), made for the screen it's on. On a phone the
kitchen counter is at the foot of every screen, the same three things in the same places. On a desk nothing is at
the foot (§3.3).


```md
 (plate) Bordet    [ Säg till Tore            ]    (drawer) Lådan
```

- **Bordet** goes back to the table, and at the table it leans back out.
- **Säg till Tore.** Tore stands behind the line (`kitchen.md`), and you write where you are, on every page. Tapped, the
  line unfolds upwards into a box the width of the phone, on top of the keyboard: the words across all of it, and under
  them Foto to the left and the arrow to the right. It grows to six lines and then scrolls. At the table Tore answers in
  the bubble on the wall; from another page the words, and a photo, go with you into the chat, which Close returns from.
  The chat's own box is the same component, unfolded (`ToreWeb.Composer`, `composer.js`, `say.css`; learned from LibreChat, 2026-12-26).
- **Lådan** slides up a wooden drawer with the rest of the app, each place a thing: the calendar
  is Plan, the bag Inköp, the jar Hemma, the book Recept, the price tag Erbjudanden, the piggy bank
  Veckobudget, the speech bubbles Chattar and the timer Inställningar. It closes on the page behind it, on
  Escape, or when something in it is tapped.
- The counter makes room while a dinner is being cooked, on a phone.
- **Quick swaps** sit in an empty chat, above its input: up to three chips that open a screen
  or send a short request, from the stored pick. After an answer, the chips are pi's suggestions
  for what to say next (`suggest_replies`); tapping one sends it.
- A page's own actions stand on the page, with words. Nothing is behind a ⋯ (2026-12-26).

### 3.2 Route map

```md
/              → The stored pick's screen (redirect)
/today         → Bordet, the table (kitchen.md)
/today?at=shop → Inköp, the stall: where the counter, the drawer and every link to Shop lead
/today?at=home → Hemma, the shelves: likewise
/plan          → Plan, the week and the month
/shop          → Inköp as a list, with this month's spending under it, from the stall's Lista
/recipes       → Recipes
/capture       → Tore's chat (presents as a sheet)
/settings      → Settings: the grouped list
/settings/:section → One setting's page (name, members, food, memory, ai, households)
/budget        → Veckobudget, from the drawer and Plan's budget line (§6.9)
/budget/receipts/:id → A receipt, over Veckobudget
/deals         → Erbjudanden, with the stores at its foot, from the drawer and Shop (§6.10)
/prep          → Prep guide, via Plan's "Förbered veckan"
/recipes?type= → Recipes on one collection, for a link to it
/recipes/:id/cook → The table with this dish laid, ready for the stove
/recipes/:id/cards → The same steps as plain cards, from "Stegen som kort" by the method
/pantry        → Hemma as a list, from the shelves' Lista
```

Removed on 2026-11-15: the review page (recipes save straight away with undo), the pantry
page (Tore keeps the pantry), the costs page (now under Shop) and `/cooking` (now in Settings).
The pantry came back on 2026-11-19 as Hemma (§6.8): a page to look at and correct, never one
that asks to be kept.

### 3.3 Navigation behavior

On a phone and a narrow tablet the counter is at the foot, and the places lie in its drawer. From 1024 px wide the
places stand on a **shelf along the left wall** (`--rail`, 12rem), two to a plank with the table's plate on top, each
with its label on the plank's edge and the one you're at in yellow. Tore has a bit of counter of his own at the
shelf's foot, with the line to him, which grows while you write. The drawer is gone, and pages use the full height.

**Going somewhere is a walk** (`assets/js/walk.js`, `assets/css/walk.css`). The places lie round the
table: Shop to the left with the offers beyond it, Recipes to the right, Hemma above, Plan below. The
page slides the way its place lies, and the place's thing is carried in an arc from the shelf, the counter or the
drawer to the wall it stands on, and the last one back. While a thing is away only its print is left
on the counter. Within a place the change is still a short cross-fade.

**Each thing has one small move of its own**, when it's set down, pointed at or tapped: the calendar
turns a page, what's in the bag hops, the jar's lid pops, the book opens, the tag swings, the pig is
fed a coin, the knob turns. With reduced motion on, nothing walks and nothing moves.

The table on a desk has the shopping list and the recipe book open beside it (`kitchen.md`).

---

## 4. Visual design direction

## 4.1 Visual metaphor

Tore is **one kitchen seen from above** (`kitchen.md`). The table is the whole picture; the other
pages are places in the same kitchen, and quieter.

- **A page starts at its wall** (`<.place>`): a band in the place's own colour with the title in
  the hand, one line about it, and the place's thing standing on the edge. Plan is the blue wall
  over the tablecloth, Shop the green counter, Hemma the wooden shelf, the budget yellow, the offers
  red. Under the wall the page is calm.
- **A dish is always on its plate** (`<.plate>`): white with a blue rim, on the table, in the week,
  in the recipe gallery and on its own page. In it lies the drawing, else the photo, else an icon.
- **Nothing is a column of lines** (2026-12-25). What belongs together lies in a box (`<.box>`): a
  white card with a coloured lid that says what's in it and how many, and shuts it when tapped. A
  row has a picture of 44 px (`<.food>`, `<.plate>`, a store's mark), its name in semibold and air
  around it. There are no hairlines between rows. Boxes stand side by side where there's room
  (`.boxes`). Plain rows, as in Settings, share one white card (`.menu-lines`); figures lie on slips
  of paper (`.slip`); an offer's price is on a tag (`.price-tag`).
- **The week lies on the tablecloth** (2026-12-25): seven plates, each with its day on a tag and a
  place card with the dish's name. Two, three and two on a phone, all seven in a row on a laptop. A
  lunch is a small plate with a yellow rim, what's baked stands on a doily. The month is a
  calendar's page.
- **Weekdays and months are written out** ("Onsdag 11 november"), through `ToreWeb.Dates`.
- **One filled button per screen**; the others are quiet.
- **Tuning stays quiet.** The week's mode sits behind "Planning for: …" below the week.
- **Removing is one step away.** A shopping item is removed from its long-press sheet.
- **A gallery tile's quick actions** (2026-11-20): on a laptop, the pointer on a tile shows Cook
  now, Put on the week and Ask Tore in its top corner, in the order of the recipe page's buttons,
  and the star in the other. Cook and the week open the recipe doing that (`?then=cook|week`), so
  Cook now still goes through the sheet before cooking when something's missing. A phone has no
  hover: a tap opens the recipe.
- **A toolbar control that an icon says is an icon only**: Recipes' gallery, list and new are
  icons, named for a screen reader and in a tooltip (2026-11-20).
- **A recipe page opens on the tablecloth**: the dish big on its plate, and the photo, when there is
  a drawing too, leaning beside it. Under it, or to its left on a laptop, the collection, the name, the
  times, the description, Cook now, Put on the week and Ask Tore. Each ingredient has its picture.
- **Every place is as wide as the next** (2026-12-25, 72rem, `<.page max_width={:xl}>`), so its title
  and its thing stand in the same spot whichever page you walk to. What's read, such as one
  setting's page, keeps to 42rem inside it.
- **Lists and dashboards use a laptop's width** (2026-11-20). Shop's list
  is one column and the month's spending another; on a wide screen the list's sections run down
  two columns in the store's order, each kept whole. Veckobudget is two columns on a laptop (the
  chart and where the money went beside the receipts); on a wide screen the chart takes the full
  width, drawn wide so its text stays a phone's size, with where the money went and the receipts
  as two equal columns under it. Veckobudget, Erbjudanden and Shop are as wide as Recipes; Plan and
  Hemma a step wider than before. Settings and the forms stay a reading column.
- **One sheet** (`<.bottom_sheet>`, 2026-12-25). Whatever opens over a page is the same sheet of paper: its
  title at the top left, × in the top right corner, and ‹ before the title when it went a step in (a day,
  then its recipes). On a phone it comes up from the bottom edge and can be pulled down by its head; on a
  laptop it's a card in the middle that settles in place. The notes on the kitchen's table are put
  away from the same corner. Nothing opens a panel of its own.
- **The evening comes to every page** (2026-12-25), when it does to the kitchen (`light.js` sets `--evening`):
  the walls dim, a lamp lights the middle of the page, and paper, plates and food keep their colours. Settings'
  lamp keeps it day or evening, or lets it follow the sun.
- **On a phone Tore ducks behind the counter** while you scroll down a page, so he's never over what you
  read, and looks up when you turn back.
- **One palette, two lights.** Köket: ink on a warm white, aubergine when the phone is dark
  (follows the phone, or `data-theme`). The walls, the table and the counter keep their colours in both.
  The main action is ink, and the lit yellow in the dark; type on it uses `--on-accent`.
- **Pictures lead where there's a dish.** Recipes is a gallery of plates, and no plate is
  ever empty (`<.plate>`, `ToreWeb.Look`) or holds a stock image.
  Its + starts from a link: paste one and the sheet closes at once while Tore reads the recipe
  in; a toast at the bottom says "Sparade …" or why it couldn't, in pi's words. Under the field are two
  pictures: **Skriv in det själv**, taking along what was typed (a link as the source, anything else as
  the name), and **Sätt ihop av andra recept**, where the parts are picked as plates.
- **A recipe is written in the book** (`ToreWeb.RecipeForm`, 2026-12-25), on the pages where it's read
  afterwards, new or changed: the plate, the name, what kind it is, minutes and servings to the left,
  what goes in and how to the right. A new dish's plate fills with pictures of what's written down
  (guessed from the name, no model). There is always one empty line after the last ingredient, Enter
  goes to the next thing to fill in, and only Spara saves. Spara and Avbryt both end on the recipe's
  page. A method left as it was isn't written again by Tore.
  A link shared to Tore opens `/recipes?url=…` (or `?text=…`, where apps like Instagram put it)
  and is read in straight away. Android offers Tore in the share sheet through the manifest's
  share target; iPhone has no share targets for web apps, so a Shortcut opens that address.
- **Anything followed with hands full is step cards** (`ToreWeb.StepCards`): one large card
  per step, a tap for the next, and "All steps" to peek ahead. The week's prep and a
  recipe's step cards use it; dinner is cooked at the stove (`kitchen.md`).

Avoid:

```md
Harsh white SaaS dashboards
Generic Tailwind cards everywhere
Dense tables
Colorful recipe-app chaos
Emoji decoration
Overused glass blur
Neon cyberpunk gradients
AI sparkle icons everywhere
```

## 4.2 Theme name

```md
Theme: Köket
```

Coral wall, blue gingham, green counter, wooden shelf, yellow where something is lit. The ink is
aubergine.

- **The walls carry the colour, the page under them doesn't.** What you read lies on a warm white.
- **One filled button per screen**, in ink.
- **A tag's colour is its meaning.** Orange is dinner, yellow baking, green sauces & sides (and
  done), blue assemblies (and the week), red tonight or missing, purple leftovers, grey quiet.
- **Red never nags.** An open Thursday is not an error.
- **Things are drawn, chrome is Phosphor.** Places are things (`<.thing>`), food and dishes are drawn
  in one style. Phosphor (MIT, vendored under `assets/vendor/phosphor`) is for the small
  controls. No emoji.

Chosen 2026-12-24, replacing Papper (ink on white, after Notion), which read as plain.

## 4.3 Color tokens

`assets/css/app.css` is the source of truth; this is a copy. Screens use these tokens only, never raw colours.

```css
/* light                     dark */
--bg:           #FFF8F3;  /* #1D1229 */
--surface:      #FFFFFF;  /* #2A1D39 */
--sunken:       #E9EEFB;  /* #37284A */

--text:         #27183F;  /* #FBF1EA */
--muted:        #6D5F78;  /* #B8A7C2 */
--subtle:       #CDBFD0;  /* #6C597B: rings and lines only, never text */

--border:       #EBDAD6;  /* #3C2C4F */
--hairline:     #F4E6DF;  /* #322441 */

--accent:       #27183F;  /* #FFD84D: the main action */
--on-accent:    #FFFFFF;  /* #27183F */

--done:         #17644D;  /* #6CC6A4 */
--warn:         #875200;  /* #F2C155 */
--danger:       #C5281A;  /* #FF8672 */
```

Tags: a tint and an ink per colour (`.tag .tag-orange` …), with a dark pair for each.

```md
orange  #FFDCC4 / #8F3D0C   dinner
yellow  #FFE68A / #614600   baking
green   #CBEBDC / #12523F   sauces & sides, done
blue    #D8E2FC / #1D3F99   assemblies, the week
red     #FFD2C8 / #A82310   tonight, missing
purple  #E8DBF6 / #573089   leftovers
grey    #EFE5EE / #5F5067   quiet
```

Muted is 5.1:1 or more on every surface; every tag ink is 5.2:1 or more on its tint, in both lights. `--subtle` is for rings
and lines only.

Color must communicate hierarchy and state, not decoration.

## 4.4 Contrast and accessibility

Minimum requirements:

```md
Normal text:        4.5:1 contrast minimum
Large text:         3:1 contrast minimum
UI components:      3:1 contrast minimum against adjacent colors
Focus indicator:    visible, high contrast, not color-only
Touch targets:      44 × 44 px minimum, 48 × 48 preferred
```

WCAG 2.2 requires at least 4.5:1 contrast for normal text, 3:1 for large text, and 3:1 for UI components and meaningful graphical objects. ([W3C][4]) Apple’s button guidance also uses at least a 44×44 pt hit region as a general rule for selectable controls. ([Apple Developer][5])

## 4.5 Typography

Two faces: titles, names of dishes and buttons are written by hand (`--font-hand`, Shantell Sans); all
that is read is plain (`--font-plain`, Familjen Grotesk). Tore serves both
itself (`priv/static/fonts`, latin and latin-ext, under the OFL).

```css
--t-display: 34px;
--t-h1:      26px;   /* page titles, bold */
--t-h2:      17px;
--t-body:    16px;
--t-meta:    14px;
--t-micro:   12px;
```

Rules:

```md
The hand is for names and for what you press, never for a paragraph or a number in a column.
Every page title is the same size and weight (`.t-display`), and sits on its wall.
Section labels are sentence case (`.section-label`), never tracked capitals.
Links say what they do, with no arrow.
Use tabular figures (`.num`) for servings, times, quantities and prices.
```

## 4.6 Shape

Corners follow hierarchy.

```css
--r-sm:   9px;    /* checkboxes, thumbnails */
--r-md:   13px;   /* inputs */
--r-lg:   16px;   /* cards */
--r-xl:   22px;   /* grouped rows, sheets */
--r-pill: 9999px; /* buttons, tags, the line to Tore */
```

## 4.7 Elevation

Cards use a border and a background. Only things that float get a shadow (`--shadow-pop`): the chat sheet,
sheets, dialogs and flashes.

## 4.8 Motion

Motion must explain causality.

Use motion for:

```md
Plan changes
Undo
Opening run receipt
Moving a meal between days
Checking grocery items
Camera capture → parsed result
AI thinking → applied result
```

Do not use motion for:

```md
Decoration
Looping ambient effects
Bouncy delight
Confetti
```

Timing (in `assets/css/app.css` since 2026-11-15):

```css
--dur-press: 90ms;   /* a press answers at once (.press scales to 0.96) */
--dur-fast:  150ms;
--dur-base:  240ms;  /* toasts, sheets' scrim, page cross-fade */
--dur-slow:  420ms;  /* arrivals (.reveal), sheets, the travelling photo */
--ease-out:    cubic-bezier(0.22, 1, 0.36, 1);
--ease-spring: cubic-bezier(0.34, 1.56, 0.64, 1);  /* only the toast's check */
```

The one signature moment: a dish's plate travels between screens. A page change
(navigate or patch) runs inside a View Transition; the plate you tap carries
`view-transition-name: dish-<id>`, and so does the plate on the page it opens. Only the
tapped plate is named, so the rest of the grid stays under the page. Reduced motion skips
the transition entirely.

**A dish looks the same wherever it's shown** (`<.plate>`): its drawing, and until someone has drawn it
the sketch of its foods it has on the table (`T.sketch`, `dish_sketch.js`). A photograph is never on the
plate; it leans by it on the recipe's page.

Material’s interaction guidance emphasizes visible states, consistent state application, and accessible visual indicators. ([Material Design][6])

---

# 5. Component system

## 5.1 App shell

### Mobile shell

```md
Top:
- <.place>: the wall with the title and a line about the page. A page that's a step in (a setting,
  Förbered veckan) keeps its place's wall and has a slip of paper at its top left that says where back leads: ‹ Plan (`<.back>`)
- A recipe opens on the tablecloth instead, with the same slip, ‹ Recept, and a bookmark ribbon at the top
  right: white and tucked in, or yellow and hanging out when it's a favourite

Main:
- Single column, max width 480–672px

Bottom:
- The counter: the table, the line to Tore, the drawer (§3.1), in ToreWeb.TabBarLive. On a desk it's the shelf on the left
```

The table itself fills the screen and never scrolls (`kitchen.md`).

### Desktop shell

The page beside the app's shelf (§3.3), with nothing over its foot. Recipes widens to six plates a row. A recipe
is an open book over the list: the plate, the name and the buttons on its left page, the ingredients and the method
on its right. Plan and Hemma are as wide as the rest.

## 5.2 Card types

### Hero card

Used for the most important thing on a screen.

```md
Examples:
- Tonight’s meal
- Current week plan status
- Grocery list readiness
```

Structure:

```md
Eyebrow
Title
One-line summary
Primary action
Optional secondary action
Image or visual anchor
```

### Decision card

Used when the user must pick or confirm.

```md
Examples:
- Three dinners to choose between for tonight
- Swap recipe suggestions
- Deal opportunity
```

Rules:

```md
Max 3 options.
Each option has one primary action.
No dense metadata.
No more than two tags.
```

### Receipt card

Used after an agentic operation.

```md
Tore adjusted the plan
3 meals changed · 12 grocery items updated

[Undo] [See changes]
```

### Memory card

Used in Settings → Kitchen Memory. One card per entry in the household memory (SPEC.md §1).

```md
Thursdays are fragile: leftovers or low-effort meals work best.
[Forget]
```

AI memory needs transparent controls. Microsoft’s Human-AI guidelines emphasize that systems should learn from behavior, adapt cautiously, and convey the consequences of user actions. ([Microsoft][7])

## 5.3 Buttons

Button hierarchy:

One set, in `app.css`, for pages and the kitchen alike. All are pills with handwritten words, and no page
styles its own.

| Class | What it is |
|---|---|
| `.pill .pill-lamp` | the one main action, in ink; also what's picked (`aria-pressed="true"`) |
| `.pill` | any other action, on pale blue. `.pill-sm` for choices in a row, `.pill-lg` for the page's own |
| `.pill-quiet`, `.pill-danger` | no fill: a way out, and taking something away |
| `.word-btn` | an action inside a line of words (Undo, Put on the list) |
| `.step-btn`, `.icon-btn`, `.sheet-btn` | round: − and +, an icon by itself, a sheet's × and ‹ |
| `.segs` (`<.tabs>`) | one thing seen several ways: the open one lies on the track |
| `.paper-slip` | a word on a slip of paper, a little askew: the way back (`<.back>`), and the chat's name |

Button labels must be verbs:

```md
Start cooking
Add to tonight
Use this deal
Skip dinner
Undo
See changes
```

Avoid:

```md
Submit
Confirm
Proceed
AI
Generate
Execute
```

## 5.4 Inputs

### Text fields

Every text field is one component (`CoreComponents.field/1`) and looks the same, except the chat's
own message box, which has no border: its send icon turns from grey to bright once something is
written (2026-11-20):

```md
At rest       grey border
Typing        blue border (the blue tag ink)
Just saved    green border, fading back in about a second and a half
Error         red border, and the reason in red under the field
```

Icons and buttons (search, +, scan, return) sit inside the box. Text is 16px, so a phone
doesn't zoom in on it.

A field on its own is sent with Enter, with no button beside it (the phone's key says Done or
Send). A field that sends something off (a recipe link, a question for Tore, Shop's add line)
looks like the chat's box: a fill, no border, the return icon inside, grey until something is
written. Shop's add line shows the scanner there while it's empty. Something just added, like a member, shows green for a moment on its new row, not on the
field. Removing something is a trash can, with no word; menus and forms of several fields keep
their words, and so does Undo.

### Asking about something on a screen

There is no command bar. The chat (Tore, the centre tab) is where you type. A screen's object
sheet has an input about the thing you touched, which asks the same chat with a line naming it:

```md
[ Anything about this day… ]
```

Behavior:

```md
- Lives inside the sheet of the day, tonight's dinner or the grocery item
- The person doesn't name the day or item; the sheet does
- A quiet working line while Tore works ("Changing the plan…")
- Tore's reply shows in a note on the screen, which can be closed
- What changed shows on the screen itself, and in the chat as a line with Undo
```

Examples:

```md
Make it leftovers from Monday
Find something quick instead
Move it to Friday
We already have this
```

Plan's "Plan the open days" asks the chat the same way, for the whole week.

### Capture input

Capture is for photos and messy input.

```md
[ Take photo ] [ Paste recipe ] [ Scan receipt ] [ Ask Tore ]
```

A photo goes to Tore with whatever was typed, and Tore reads it itself. With no words:

```md
Receipt → Logged as a cost, with Undo
Recipe photo → Saved, with Undo
Shelf or fridge → Into the pantry, a line with Undo per item
Unknown → Ask what to do
```

Tore stands at the counter and what's said hangs in the air as bubbles: his white, with the first of a run's tail
towards him, theirs blue on the right. A phone gives it the whole screen. On a desk one counter runs along the foot
with the line to write on, and he stands between the app's shelf and his words. His answers are set as markdown
(`.chat-md`) with a caret while they stream in. A change pi made is a slip with a check and Undo. The line grows with
what's written, Enter sends and Shift+Enter is a new line; while pi works, the arrow becomes Stop, which aborts it and
keeps what it had written. The camera is at the line's start. With nothing said yet he asks "What do you need?", and
the last few chats hang on the order rail at the top.

The tray opens on today's chat, the one last used if that was today; from a new day it starts a
new one, and the old ones stay in the list. A new-chat button (a pencil) sits beside the close.
The chat's title sits top left: pi names it after its first answer (while a chat has no title,
Tore asks pi for one with each message, and the person's bubble shows only their words), and
tapping it lets the person change it (Enter or leaving the field saves). The caret beside it opens their chats, latest used
first, each with pi's one-line summary under its title, with New chat at the top and a search
field (focused) that narrows the list by title, tags and summary. Asking in a chat for an earlier
one ("laxgrejen från förra veckan") has pi find it and open it; the tray goes there. A new chat is empty until something is sent in it. A recipe's
own conversation shows "About <dish>" instead and isn't in the list.


---

# 6. Screen specs

## 6.1 Bordet (`/today`)

### Job

Answer:

```md
What are we eating, and what does it need?
```

The table with the week on it. What it holds and how it works is in `kitchen.md`; it replaced Today on
2026-12-25. What Today knew is still there:

- **What's missing** shows when you lean in over a plate: each thing it takes lies around it, with what
  isn't at home put aside; Put on the list, or say it's at home. What Tore isn't sure about asks
  "Finns hemma" or "Slut".
- **Something else** offers dishes that suit the day; Eat out and Clear are beside it, with Ångra.
- **From 21:00** the first plate is tomorrow's, since that's what can still be sorted out.
- **The bubble** says at most one thing: what just happened with its Ångra, else the home pick's one
  note with its action, else what should be used up soon. It says nothing twice.

### Before cooking (2026-11-19)

From a recipe's page, Cook now with something missing opens a sheet; with everything at home it goes
straight to the stove:

```md
Before you start
Tore can't find these at home. Tap what you do have.
[onion, grey]   [pot of cream, grey]             laid out on the cloth, as round the plate
 Gul lök          Crème fraîche
 missing          missing                         tapped: its colours back, "At home"
Have something instead?  [rödlök, gräddfil     ] [Check]
  Gul lök → rödlök
  Crème fraîche → gräddfil · stir in on low heat
[Cook with these]  Cook anyway
```

Taps are free and only count for this cook. Check asks pi once for all of it, in the person's
chat. Nothing is saved. The stove uses the swap's name for the whole word ("Skiva vitlöken" →
"Skiva vitlökspulver").

### Rules

```md
The table never scrolls.
The table shows seven days, never a calendar: that is Plan.
The table must not show spending.
The bubble says one thing at a time.
```

## 6.2 Plan

### Job

Answer:

```md
What should the week look like?
```

### Layout

Plan is the week laid on the tablecloth, or the month as a calendar's page (2026-12-25):

```md
"Vecka 52"                                       the calendar, its thing
21–27 december · runt 612 av 1 400 kr      ← one line: the dates and the money
[Vecka] [Månad]  ‹ ›  [Förbered veckan]  [Planera 4 dagar]   ← each in its spot whatever the title says
Tore planerade veckan själv den 5 december.  Ångra   ← a week Tore planned itself
the cloth: seven plates, Monday first. Under each its day on a tag ("fre 25") and a place card
           with the dish's name; the lunch and what's baked on small plates at its edge
Planera för: vardag                        ← the week's mode, folded
```

A week Tore planned on its own (the `plan_week` job, `Tore.WeekAhead`) says so in one quiet line under the
views (2026-12-08), with Ångra. Ångra takes back the dinners Tore put there that still stand
from today on; a day changed since, by a tap or in the chat, stays. The shopping list it made
stays too. The line goes once nothing of Tore's is left (`Tore.WeekAhead.planned/3`).

Lunch (2026-11-20) is optional and never the default: nothing plans one unasked. Weekends,
Swedish public holidays and days the household is off have an empty small plate marked "Lunch";
any day's sheet has it too. A lunch has servings and "Ta bort lunch"; no skip or eating out. A day
off reads "Fridag" on its card. The month grid shows dinners only.

Baking (2026-12-25) stands on a doily beside the day's plate, only when some is planned. Any day's
sheet has "Bakning"; it offers the baking recipes and has "Ta bort bakningen".

Month: the heading is the month ("November 2026", ‹ › step a month) with how many dinners are
planned under it; a calendar of seven columns, Monday first, each day its number (today's in
red) over the dinner's plate, an empty square when nothing is planned. A day opens its week.
Servings are set in the day's sheet, not shown on the cloth.

### A plate on the cloth

| The day | What its plate shows |
|---|---|
| planned | the dish; a day that has been is faded |
| tonight | its tag is yellow |
| cooked | "Lagad" stamped over the plate, when Done was pressed that day |
| made ahead or left over | the dish under a glass dome, "Rester från söndag" on its card; the day it's left from says "Rester till söndag" |
| empty | an empty plate with a +, faint once the day has been |
| skipped, eating out | an empty plate, "Ingen" or "Ute" on the card, no guilt copy |

### A day up close (`ToreWeb.DaySheet`, 2026-12-25)

Tapping a plate opens the sheet: the plate on a piece of cloth with its lunch and baking beside it,
each a tap away, and next to it what can be done.

- **Byt rätt** opens the recipe book in the same sheet: the dishes as plates, those that suit the day
  first with the reason under them, then the rest, and a search. An empty day opens there at once. A
  tap lays the dish and shuts the sheet.
- What's suggested is told apart: a reason all of them share isn't said, the day's own dish isn't
  offered, and what's planned elsewhere that week comes last.
- Servings, **Rester till** a later day that week (it gets the dish under a dome, and nothing is bought or
  cooked for it), eating out, skipping, removing, and keeping Tore's hands off the day. A day that's
  been cooked isn't eaten out, skipped or kept any more.
- **Everything saves as it's done**, and every change is answered on the undo line, in the same place
  whatever it was: "Lördagens middag är Tacos · Ångra". Ångra puts the day back exactly as it was,
  with servings and all (`Planning.slots_before/2`, `restore_slots/3`). Tapped again it goes back
  through the change before, as long as the line has stayed up. A sheet lies over the line, whose
  time waits until it's shut.

Eating out:

```md
Works on any day, with or without a recipe. Cancels any recipe that day
Optional place and amount, now or later from the same sheet
"Not eating out", or picking a recipe, removes it and its cost entry
Not a plan gap. Tore's planner leaves the day alone
```

Days trade places by dragging on the kitchen's table (`kitchen.md`), not here.

Ask about a day (§5.4):

```md
Input inside the open day sheet, sent to the chat with the day named
Tore's reply shows in a note; changed days animate subtly
```

Calm rules:

```md
Quiet placeholder copy ("Anything about this day…")
No AI branding, no AI iconography
Silent until used — no idle affordance calling attention to itself
```

### Critical rule

Skipping is neutral:

```md
Thursday skipped
[Undo]
```

Never:

```md
Why are you skipping?
This may affect your plan.
You are behind.
```

The current spec explicitly says skipping is first-class and neutral, with no “why?” and no cascade warning. 

## 6.3 Shop

### Job

Answer:

```md
What do we need to buy?
```

### Layout

Shop is a to-do page (2026-11-18):

```md
Icon + "Shop"
3 left · week 47
+ Add, e.g. 2 l milk                  [scan]   ← one line, sticky
⌄ [Fruit & veg] 2
    [ ] Gul lök     till kvällens kycklinggryta     3 st
⌄ [Dairy & eggs] 1
› [In the basket] 1                            ← folded shut
This month's spending (§6.7)
⋯   Show as text
```

Sections are tinted tags that fold (green fruit, veg and herbs; blue dairy, frozen and fish;
yellow the pantry and bread; orange meat and deli; grey the rest). Checkboxes are square.

### List status card

```md
Ready for this week
42 items · updated after Tuesday’s swap

[See plan changes]
```

### Grocery item

```md
[ ] Greek yoghurt
    Dairy · for Wednesday chicken
```

Checked state:

```md
[x] Greek yoghurt
    Added to pantry belief
```

### Grouping

Default groups:

```md
Produce
Protein
Dairy
Dry goods
Frozen
Household
Other
```

Rules:

```md
Manual add always works.
Offline/LLM failure must not block shopping.
Checked items may update pantry belief silently.
Do not show pantry as exact truth.
```

Sections come from the item's ingredient with no model. A name Tore hasn't learned waits in
"Other" and moves once it has.

### Scanner (2026-11-16)

A round button beside "Show as text" opens a sheet:

```md
Scan what you unpack                         ✕
┌──────────────────────────────┐
│  camera, with a saffron frame │
└──────────────────────────────┘
Hold a barcode in the frame.
✓ Mjölk is in the pantry              Undo
✓ Bröd ticked off the list            Undo
```

- A pack is read once while it stays in view; the frame pulses when one is caught.
- "Looking it up…" while a new code is looked up; a code nobody knows asks for its name inline.
- Undo takes the pack out of the pantry, or unticks the item, as tapping it on the list does.
- If the camera can't be used, the sheet says so and points at adding by name.

This follows your spec’s rule that groceries are the reliability anchor and must survive missing plans, missing pantry data, and LLM failure. 

### Grocery-row long-press sheet (shipped, 2026-08)

Long-pressing a grocery row (500 ms) raises an item sheet, mirroring §6.2's
slot sheet:

```md
Greek yoghurt
─────────────────────────────
[ input field scoped to this item ]
```

The scoped input goes to the person's chat with a line naming the item
(`From the Shop screen, about "Greek yoghurt" on this week's shopping list: …`),
and Tore's reply shows in a note under the header (§5.4). Calm rules as §6.2's slot sheet: quiet placeholder ("Anything
about this item…"), no AI branding, silent until used. Escape or the scrim
closes without dispatching.

## 6.4 Capture

### Job

Answer:

```md
What can Tore do with this?
```

### Layout

```md
Sheet over the current screen, from the centre tab
- The conversation, from where it was
- Quick swaps above the input
- Input: text, photos, send
```

### Capture result pattern

Each change Tore makes is a line with Undo, not a paragraph:

```md
Logged the receipt · ICA · 438 kr        [Undo]
Saved Kycklingspett med tzatziki         [Undo]
Added mjölk to the pantry                [Undo]
```

Tore's words around them stay short: what it did in a line, or the one question it needs answered.

### Rule

The default outcome should be a change made, not a question. A photo with no words is something to
act on: a receipt logged, a recipe saved, a shelf or fridge put into the pantry.

## 6.5 Cooking mode

### Job

Answer:

```md
What do I do right now?
```

At the stove (`kitchen.md`), 2026-12-25. One step at a time: the instruction in the hand with its
amounts under it, the gear the step needs, the heat scale when something is cooking, and the next
button in the same place all the way through.

### Visual rules

```md
One instruction, large.
Only the gear the step needs.
A clock for everything that's on, always in sight.
No planning, no shopping, no notes from Tore.
```

"The whole plan" lists every step with its time. The same steps are plain cards at
`/recipes/:id/cards` (`ToreWeb.StepCards`): one card per step, how far along, Next.

## 6.6 Settings

### Job

Answer:

```md
What does Tore know, and how can I correct it?
```

### Sections

One grouped list, like a phone's own settings (2026-11-20). Each row shows what it's set to, and
opens its setting on a page of its own (`/settings/<section>`, with ‹ Settings back to the list).
Like the other pages, each has its tinted duotone icon above its title, and the same icon small on
its row (2026-11-21): Settings gear (grey), Namn house (orange), Medlemmar users (blue), Kost och
allergier carrot (green), Saker Tore har lärt sig brain (purple), AI-användning coins (yellow),
Dina hushåll buildings (grey). The rows that aren't pages have one too, so every label lines up:
Språk translate, Utseende half circle, Logga ut sign-out (red).

```md
Household     Name › · Members › · Language (shown, chosen once)
Food          Diet and allergies ›
Tore          Things Tore has learned › · AI usage › · Plan the coming week  [switch]
This device   Look  [System | Light | Dark]
Account       Your households › (two or more) · Sign out
```

The look is the device's, kept in the browser, so it's chosen on the list itself.

Plan the coming week (2026-12-11, calendar, blue) is a switch on the list, on by default: whether
Tore plans next week's open days between Friday and Sunday once the offers are in
(`households.plans_week`, `Tore.WeekAhead`). Anyone in the household may turn it off; "Plan the
open days" on Plan and the chat still plan when asked.

Diet and allergies are two rows of chips, "We eat" and "Never include". Every plan is
checked against them. A chosen chip is filled in the text colour, not saffron.

Household shows its name, which can be renamed, and the language, picked once and locked afterwards.

### Members

```md
Gustaf      gustaf          [Leave]
Anna        anna            [Remove]
bo          Joins at their first sign-in   [Remove]

Pocket ID username
[Add]

Sign out
```

Rules:

```md
Pocket ID's groups decide who may sign in. Tore decides only who shares a household.
Add someone by their Pocket ID username. No codes, no roles, no invite links, no confirmation.
Someone who hasn't signed in yet waits in the list and joins at their first sign-in.
Remove and Leave on members appear only when there is more than one member: the last member can't leave.
Someone still waiting can always be removed.
A removed member's open screens close.
"Sign out" ends the session in this browser and closes its other open tabs.
```

### Your households

```md
Rydholms        Current
Anna & Bo       [Switch]
```

Rules:

```md
Shown only to someone in two or more households.
Switching changes whose plan, list and recipes every screen shows.
```

### AI usage

```md
Use my credits for this household   [On]
```

Rules:

```md
Only someone with the tore_ai claim sees the switch, and only for themselves.
Everyone else sees who sponsors the household ("AI uses Gustaf's credits."), or "AI is off for this household."
Being added to a household never turns it on.
```

### First sign-in: language

```md
Welcome to Tore

Pick the language your household keeps its recipes, lists and receipts in. It can't be changed later.

[Svenska]
[English]
```

Rules:

```md
Shown at /welcome to a household's members until one of them picks. Everything the household stores is in this language.
It can't be changed later. New members, and anyone moved into it, start in it.
```

### Kitchen Memory

```md
Things Tore has learned

Your household                 ▰▰▱▱▱▱  40% full
Two adults and a six-year-old who dislikes mushrooms.   [Forget]

Notes                          ▰▱▱▱▱▱  25% full
Thursdays are fragile: leftovers or low-effort meals work best.   [Forget]
Fish rarely sticks on weekdays.                         [Forget]
```

Entries come from the weekly review and from what people tell Capture. Forgetting one is direct.
How full each part is shows as a small bar filled in blue (`.meter`), with the number beside it.

Rules:

```md
No rating UI.
No onboarding questionnaire.
No forced preference maintenance.
No AI debug logs for normal users.
```

Google’s PAIR guidance emphasizes that AI products need clear mental models, staged expectation-setting, and feedback/control mechanisms, especially because AI systems adapt over time. ([Pair][8])

## 6.7 Spending (under Shop)

What did food cost this month? It ends the Shop screen, below the add field.

```md
Spent this month                    [📷 Scan receipt]
1 610 kr
+12% compared with last month

ICA Kvantum   8/11             813 kr
Sushibaren    13/11            450 kr
```

Rules:

```md
No page of its own (2026-11-15). Scanning sits where the shopping ends.
A receipt is a photo, here or in the chat. No typed form.
No tabs, charts or breakdowns: nothing here that changes what Tore does next.
Receipts record cost only. They never change the list.
```

---

## 6.8 Hemma (2026-11-19)

### Job

Show what Tore believes is at home, and let it be corrected in one tap. Tore keeps the
pantry (§2.4): Shop's ticks put things here, Done in cook mode uses them up. Nothing on this
page asks to be done.

### Layout

- Title Hemma, with "8 saker · 3 går ut snart".
- One line to put something away, as on Shop: "1 l mjölk". It's sure from then on.
- Groups, each a box that shuts like Shop's sections, three abreast on a laptop: Kyl (dairy, meat, fish, deli), Frukt
  & grönt, Frys, Skafferi (the rest), and Slut folded shut at the bottom. A row sits where its
  section puts it until the household moves it (2026-12-01).
- A row: its picture, the name, the amount or when it was bought, and at most one thing said
  about it at the end. The picture is one Claude drew for Tore in the dishes' style (2026-12-25;
  `docs/specs/kitchen.md`, "The picture bank"), 44 px, with no tile behind it. The words in its name
  say which one (`Tore.Pantry.PictureWords`); when they say nothing Jev picks one, and until then, or
  when none fits and it's still to be drawn, the row has its category's (milk for dairy, beef for
  meat, a spray bottle for household things, a grocery bag when Tore doesn't know). Under Slut it's faded and
  grey. There are no photos: pack photos and the household's own were dropped (2026-11-20)
  for one consistent look.

### What a row says

- **Går ut fre** (red): a date from the label or the household, two days off or less.
- **Nog till fre** (red): the same, when Tore estimated the date from shelf life.
- **Gick ut igår** (red): a date it has outlived. Tapping asks.
- **Slut?** (grey): Tore isn't sure any more. Tapping asks.
- Asking puts **Finns** and **Slut** where the tag was. Finns makes it sure (and drops a
  date it outlived); Slut moves it to Slut. Under Slut, **Finns** brings it back.

### A row's sheet (2026-12-01)

- What's left: − and + by a pack, or a step of its unit (100 g or ml, 10 cl, ½ kg or l, else
  one), and a field with a Save button. The field takes a text keyboard: a phone's number pad
  has no return key and no letters for "g".
- Kept in: Kyl, Frukt & grönt, Frys, Skafferi; the one it's in is lit, and a tap moves it
  (`pantry_items.place`). Into Frys it keeps three months; out of Frys, thawed, two days at
  most; both are guesses. Used up and bought again, it goes where its section puts it.
- Best before, Slut and Ta bort.

## 6.9 Veckobudget (2026-11-19)

### Job

Answer one question mid-week: where does this week land against the budget? A past-tense page
to read; the only thing to change on it is the budget itself. Mockup: "Veckobudget" in the
Tore kitchen pages artifact.

### Layout

- The top bar names the page; there's no title repeating it. Then "Vecka 47 · 16–22
  november", the one sentence "Veckan landar runt 972 kr", and a tag: "72 kr över budget"
  (red) or "226 kr under budget" (green). No budget, no tag.
- Once a forecast with a range has earned the page (SPEC.md, "Forecast": it beat the one below
  over the last weeks and its range held about 80 % of the time), the sentence is the range,
  to the ten kronor, wide side out: "Veckan landar på 940–1 010 kr". Once the simulation has
  earned it, a muted "12 % risk att gå över budget" sits beside the tag (1–99 %, never a sure
  thing). Which forecast has earned it is worked out after the page opens, so until then, and
  until there is history, the page reads as above.
- Four numbers, two by two on a phone, in a row on a laptop: **Budget** (tap the number or
  its pencil to change it in place; it becomes the household's budget and a week's own gives
  way to it; blank means none), **Betalt hittills** (receipts towards this week), **Kvar
  enligt planen** (expected minus paid, with how many open days were counted), **Snitt per
  vecka** (the weeks before this one that had receipts).
- **Åtta veckor**: what each week paid, one sage hue. Earlier weeks pale, this week strong
  with what's still expected paler above it ("≈972"), each week's budget as a dashed line that
  steps where it changed, named where it starts ("Budget 1 400") and at each step ("1 500").
  Changing the budget on the page sets it from the week shown on. A week over
  budget shows only as its red number. Each bar says its week and amount on hover.
- **Var pengarna gick**: the last four weeks' receipt lines by Shop's sections, costliest
  first, each a bar in its section's tint with kronor and share. A row opens to its five
  costliest items ("Kycklinglårfilé · 3 gånger · 327 kr").
- **Kvitton**: the latest receipts, a date, the store's initial and name, the total.
- On a laptop the chart and the sections sit side by side, the receipts under them.

### A receipt

Opens from Kvitton at `/budget/receipts/:id`: slides in from the right, beside the page on a
laptop and over it on a phone. Store, date, the week it counts towards (a tag; tap to move it to
the other week), total. Then its lines grouped by section with subtotals, costliest first. Tap
a line to list the sections and move it; its section is what Tore was told when it logged
the receipt, otherwise Övrigt.

## 6.10 Erbjudanden (2026-11-20)

### Job

Answer: what's on offer this week that we'd buy anyway? Mockups: "Erbjudanden, its own page"
and "Erbjudanden on a laptop" in the Tore kitchen pages artifact. The groups come from what Tore
already knows (`Tore.Deals.page/3`), and one from Jev's guesses (2026-11-20, below).

### Layout

- "Vecka 47 · 16–22 november", then one sentence: "Spara runt 62 kr på sånt ni ändå köper",
  the best deal per ingredient over the first two groups.
- **Till veckans middagar** (orange): deals on what a dinner from today on calls for, with the
  dinner's name. **Sånt ni brukar köpa** (green): deals on the household's basics. Jev
  (`Tore.Deals.Picks`) sorts every
  offer from the household's diet, memory, meals, basics, recent receipts and recipes: something
  they buy joins Sånt ni brukar köpa; **Kanske något för er** (blue, open, surest first) is what
  they might want; **Inte för er** (grey, folded, last) is what Jev is at least half sure isn't
  for them (cat food for a household without a cat); what it says no to unsurely is in **Övriga
  erbjudanden** (grey, folded). It guesses from the little it knows at first and gets better as
  receipts come in.
- What Jev hasn't been asked about, which is everything for a household without AI, stands by
  department (2026-12-25), in the order the household walks its store (`Tore.Shop.Walk`). ICA says
  where each offer is found. **Annat än mat** (grey, folded, last) is the rest of a big store:
  books, clothes, televisions, as small price tags in a crate. Neither Jev nor pi is asked about those.
- The open crate's lid comes along down the page. A crate's lid stays where it is when the crate opens, with what's in it under its row; one is open at a time.
- With more than four departments, a sign for each hangs from the awning: tap it to go there. The
  awning's edge and the signs stay in sight down the page, and the sign for where you are is lit.
  On a phone a department is one to three shelves you pull sideways.
- A deal: its picture on the shelf, and on the label the price ("89 kr", "2 för 20", "99 kr/kg";
  one without a price says what it gives, "3 för 2", "−25 %"), its name, its size or the meal it's
  for, the regular price and the store's logo. "t.o.m." is there only when it doesn't end with the
  week, and the store's town only when another store of the chain hasn't got the offer; the same
  offer at two stores is one. What nothing is known of is a box.
- A tap puts it on this week's list, under its ingredient's name when it's matched to one: it flies
  into the nearest bag in sight, its shape stays on the shelf, and its place says "På listan". A tap on that takes it out.
  On a phone the bag stands at the bottom right, whatever you've scrolled to. The
  item remembers its offer: if the store withdraws it before the item is ticked, Shop asks under
  the item, "Erbjudandet är borta. Behålla?", with Behåll and Ta bort. An offer that simply runs
  to its end date asks nothing.
- A folded group opened by hand stays open as the page updates (a + in it).
- A store's logo is the one its own site gives phones (`Tore.Deals.Logo`), taken from the page
  Tore reads offers from, so it costs no extra request and each morning keeps it current; the
  store's first letter until its page has been read.
- **Butiker** at the foot: each store with its offers this week, a switch, and × to remove.
  "Hämta nu" beside the heading reads every store switched on now, as the morning does (the
  button spins and waits), and a toast says how many offers there are or which store it
  couldn't read.
  Under the page's title, "Från 2 butiker" goes there.
  "Lägg till butik" opens the link field; it's open from the start when there are none. A link
  Tore has no parser for gets "Tore kan inte läsa den butiken än". A store just added is read at
  once, in the background, and a toast says how many offers Tore found, or that it couldn't
  read the store now (it tries again every morning).
- Without stores: "Erbjudanden från butikerna ni handlar i", and an empty stall with the link field
  on a sign that hangs from the awning. With stores but
  nothing in yet: that Tore reads them every morning.
- Shop links here from a row of pills under its "kvar · vecka" line, beside Hemma (2026-12-01):
  "Erbjudanden", with how many offers on what the meals call for or is usually bought aren't on
  the list yet ("· 3 inte på listan"; on a phone the number only).

# 7. Agentic interaction patterns

## 7.1 Run receipt

Every state-changing agent action ends with a compact receipt.

```md
Tore adjusted the plan
3 meals changed · grocery list refreshed

[Undo] [See changes]
```

Expanded:

```md
Plan
+ Wednesday: Chicken yoghurt skewers
~ Friday: Leftovers from Wednesday
- Thursday: Salmon pasta

Shop
+ chicken thighs
+ Greek yoghurt
- salmon

Why
Pork deal was used elsewhere. Wednesday recipe creates leftovers.
```

## 7.2 Thinking state

Do not show a fake chatbot typing indicator.

Use operational language:

```md
Checking the week…
Looking at deals…
Updating groceries…
Verifying changes…
```

Keep it short. No anthropomorphic “I’m thinking.”

## 7.3 Failure state

```md
Tore couldn’t safely update the plan
The salmon reference matched two recipes.

[Choose recipe] [Cancel]
```

Rules:

```md
Tell the user what blocked the action.
Offer a repair action.
Do not expose tool-call internals.
Do not blame the model.
```

## 7.4 Undo

Undo must be immediate and visible after any reversible action.

```md
Thursday skipped
[Undo]
```

```md
Plan updated
[Undo] [See changes]
```

NN/g’s usability heuristics explicitly call out undo/redo and clear exits as part of user control and freedom. ([Nielsen Norman Group][1])

## 7.5 “Why this?”

Use tiny, optional explainability.

```md
Pork skewers
35 min · uses ICA deal

[Why this?]
```

Expanded:

```md
Why Tore picked this
- Pork is on sale this week
- Similar recipes were kept recently
- Works as leftovers for Friday
```

Do not show reasoning by default. Show just enough to build trust.

---

# 8. Empty states

Empty states must be useful, not decorative.

## Bordet empty

```md
Bordet är tomt.
[Planera veckan]
```

Empty plates have a +. Said in the bubble; the plates, the shelf and the bag stay where they are.

## Plan empty

```md
This week is open
Plan a calm week in one step.

[Plan 4 dinners]
[Use deals]
```

## Shop empty

```md
Nothing to buy yet
Add items manually or generate from the week.

[Add item]
[Build from plan]
```

## Kitchen Memory empty

```md
No kitchen memory yet
Tore learns quietly from skips, swaps, leftovers, and repeated choices.
```

No illustrations unless they are exceptionally tasteful. Most empty states should be typography + one action.

---

# 9. Responsive behavior

## Mobile

```md
Single column
Bottom nav
Sticky command/input surfaces
Bottom sheets for slot actions
Large hit targets
No hover-only affordances
```

## Tablet

```md
The table as on a phone, larger, with the wall above it.

Plan can show 7-day horizontal board.
```

## Desktop

See §3.3 and the desktop shell in §5.1.

WCAG’s reflow guidance also matters for the web app: content should adapt without loss of information/functionality and avoid two-dimensional scrolling except where the layout itself requires it. ([W3C][4])

---

# 10. Microcopy rules

## Voice

Use Swedish in the app, but English examples here.

Tone:

```md
Matter-of-fact
Warm
Brief
Never guilt-inducing
Never overly enthusiastic
Never “AI assistant” theatrical
```

Good:

```md
Dinner is planned.
Rice is already prepped.
Thursday is open.
Tore changed 3 meals.
This is probably in your pantry.
```

Bad:

```md
Great job!
Oopsie!
Your AI chef has a suggestion!
You forgot to plan Thursday.
Let’s optimize your food journey.
```

## Vocabulary

Use household language:

```md
Dinner
Tonight
Tomorrow
Leftovers
Shopping list
Probably have
Use before Friday
Already prepped
```

Avoid system language:

```md
LLM
Agent
Tool call
Inference
Aggregate
Decider
Pipeline
```

---

# 11. Accessibility requirements

## Baseline

```md
WCAG 2.2 AA minimum.
Keyboard navigable.
Visible focus.
Screen-reader labels.
No color-only meaning.
No text embedded in images.
Reduced motion support.
Hit targets 44×44 minimum.
```

## Focus

Every interactive element must have:

```md
:focus-visible outline
minimum 2px visual indicator
contrast against both element and background
```

What opens over a page (a sheet, a recipe) takes the focus, and gives it back to what opened it
(`assets/js/focus.js`). Tab stays inside a sheet. The arrow keys go along a `tablist`.

## Reduced motion

When `prefers-reduced-motion: reduce`:

```md
Disable springy transitions.
Keep opacity/fade under 120ms.
Do not animate meal movement across screen.
Use instant state change + highlight.
```

## Screen reader language

Expose semantic states:

```md
"Tuesday, planned, Pork skewers, 35 minutes"
"Thursday, skipped"
"Greek yoghurt, checked, added to pantry belief"
"Plan updated, undo available"
```

W3C’s WCAG quick reference is the implementation companion for accessibility success criteria and techniques. ([W3C][9])

---

# 12. Implementation guidance for Phoenix LiveView

## 12.1 Components

Create UI primitives:

```elixir
ToreWeb.UI.Shell
ToreWeb.UI.TopBar
ToreWeb.UI.BottomNav
ToreWeb.UI.LeftRail
ToreWeb.UI.Card
ToreWeb.UI.HeroCard
ToreWeb.UI.DecisionCard
ToreWeb.UI.RunReceipt
ToreWeb.UI.CommandBar
ToreWeb.UI.BottomSheet
ToreWeb.UI.WeekStrip
ToreWeb.UI.MealSlot
ToreWeb.UI.GroceryItem
ToreWeb.UI.EmptyState
```

## 12.2 Design tokens

The tokens live at the top of `assets/css/app.css`: colour (§4.3), radius, shadow, type
scale and tap size. Screens use those tokens only, never raw colours or one-off values.

## 12.3 LiveView states

Every async/agentic surface should explicitly model:

```elixir
:idle
:submitting
:running
:applied
:failed
:reverted
```

Do not infer UI status from string messages. Use explicit assigns.

## 12.4 Run receipt assign

```elixir
%{
  title: "Tore adjusted the plan",
  summary: "3 meals changed · grocery list refreshed",
  changes: [
    %{kind: :plan, label: "Tuesday", before: "Salmon pasta", after: "Pork skewers"},
    %{kind: :grocery, label: "Greek yoghurt", before: nil, after: "added"}
  ],
  reason: [
    "Pork matches this week's deal",
    "Friday works better as leftovers"
  ],
  undo_event_id: "...",
  status: :applied
}
```

## 12.5 Slots should not be tables

The Plan UI must not render days as equal-weight CRUD cells. A meal slot is a **decision card**, not a database row.

---

# 13. Design review checklist

Before merging UI work, answer:

```md
Can the screen's primary job be understood in two seconds?
Is there one dominant action?
Is there less text than before?
Can the user undo meaningful changes?
Does the UI explain AI changes without exposing internals?
Does the screen work if the LLM fails?
Does manual grocery add still work?
Are pantry and costs still demoted?
Are touch targets large enough?
Is focus visible?
Is important meaning available without color?
Does it avoid generic SaaS/card/table clutter?
```

---

# 14. Non-goals

Do not build:

```md
A recipe discovery social feed
A pantry management dashboard
A cost analytics dashboard in main nav
A chatbot-first app
Push notifications
Meal ratings
A big onboarding questionnaire
A generic admin settings maze
AI mascot/personality
```

Your current spec already removes the primary pantry route, moves costs out of main nav, bans meal ratings, bans “you haven’t logged in” reminders, and treats pantry as approximate inference rather than a management screen. 

---

# 15. The key product move

The most important UI idea is this:

Tore should show outcomes, not process.
```

The user should mostly see:

```md
Tonight
This week
Shopping list
Useful opportunity
Clean undoable changes
```

Not:

```md
Prompts
Agents
Models
Pipelines
Pantry tables
Debug traces
Recipe databases
Cost dashboards
```

That is how Tore gets the “agentic harness for food” feeling while still being beautiful: **the intelligence is operational, the interface is quiet, and the user remains in control.**

[1]: https://www.nngroup.com/articles/ten-usability-heuristics/ "10 Usability Heuristics for User Interface Design - NN/G"
[2]: https://www.microsoft.com/en-us/research/project/guidelines-for-human-ai-interaction/ "Guidelines for Human-AI Interaction - Microsoft Research"
[3]: https://m3.material.io/foundations/design-tokens?utm_source=chatgpt.com "Design tokens – Material Design 3"
[4]: https://www.w3.org/TR/WCAG22/ "Web Content Accessibility Guidelines (WCAG) 2.2"
[5]: https://developer.apple.com/design/human-interface-guidelines/buttons?utm_source=chatgpt.com "Buttons | Apple Developer Documentation"
[6]: https://m3.material.io/foundations/interaction/states?utm_source=chatgpt.com "States – Material Design 3"
[7]: https://www.microsoft.com/en-us/research/blog/guidelines-for-human-ai-interaction-design/?utm_source=chatgpt.com "Guidelines for human-AI interaction design"
[8]: https://pair.withgoogle.com/chapter/mental-models/ "Mental Models"
[9]: https://www.w3.org/WAI/WCAG22/quickref/ "How to Meet WCAG (Quickref Reference)"

---

# 16. Enforcement (the Kole doctrine)

This section is the non-negotiable checklist that turns the principles above into
rules you can fail a PR on. The earlier sections explain *why*; this section
states *what must be true* before UI work merges.

Companion BE spec: `docs/specs/run-receipts.md` defines the artifact and undo
machinery this section depends on.

## 16.1 The product is not what people think it is

Tore is not a recipe app, grocery app, pantry app, or AI chat app. The central
object is **household food state**: tonight's plan, the week, what needs
buying, what's already handled, what's uncertain, what the agent changed.

The UI must answer these questions, in this order:

```md
What are we eating?
What needs buying?
What is already handled?
What is uncertain?
What did Tore change?
```

It must not answer:

```md
What are my recipes?
What's in my pantry?
What did Tore's pipeline do?
```

## 16.2 Top-level surfaces are operational, not entity-shaped

Allowed top-level destinations:

```md
Bordet · Tore · the drawer, or on a desk the shelf (Plan, Shop, Recipes and the rest)
```

Recipes earned its tab on 2026-11-17: the household keeps baking, sauces and assemblies there
to find and start right away, without putting them on the week. It is a library you start
from (each recipe is a page with Cook/Bake now), not a table to manage.

Forbidden as top-level nav:

```md
Pantry
Deals
Receipts
Costs
KitchenRuns
Ingredients
```

Those are system resources and must appear contextually inside an operational
surface.

## 16.2a Pages and collections (2026-11-17)

Borrowed from Notion's structure, and since 2026-11-18 its look too (Papper, §4.2).

- **A recipe is a page:** cover photo, title, then quiet property rows (Collection, Time,
  Servings as a stepper that scales the amounts, At home, Source, Last made), then three
  actions (Cook/Bake now, Put on the week, Ask Tore), then sections. Edit and Delete are the last row, "Receptet". Ask Tore
  opens the tray on that recipe's own conversation ("About <dish>"), which is there again next
  time. What's missing is asked about when cooking starts. The name is on the cover photo.
- **Put on the week** lists the next seven days. Tapping a day puts the dish there (green,
  with a tick); another day moves it, the same day again takes it off. "On Saturday · Undo"
  stays on one line under the days. A day that had the dish before shows it in plain text.
- **At home** checks the recipe against the pantry with no model: "All of it", or what's
  missing with Put on the list. When all of it is already on this week's list (not ticked off),
  it says so from the start, with their names, as the table does.
- **Collections** are Dinner, Baking, Sauces & sides and Assemblies, each with a Phosphor
  icon and a tag colour (orange, yellow, green, blue). Recipes groups by them under their
  tags, in a Gallery (two to a row, 4:5 pictures, the name and time on the picture) or a List (one line
  each); the kinds stand side by side at the head of the page, each with
  its picture and how many there are, and stay in sight down the shelves: one tap shows that kind
  alone, All shows them all (2026-12-25). Search and filters open below them, never above. The
  table's recipe book has the same five. The view chosen is remembered per person. Only
  dinners are planned or suggested for a day.
- **Every dish has an icon**, read from its name (Swedish or English) and otherwise its
  collection's; no model is asked (`ToreWeb.Look.icon/1`). No emoji anywhere.
- **A meal of parts** (2026-11-19, `.docs/specs/meal-parts.md`): a dinner put together from
  other recipes, "Entrecote med bearnaise" from Bearnaise, Stekt entrecote, Pommes i airfryer
  and Tomatsallad. It follows its parts. Its page has a **Delar** row linking them, its
  ingredients under each part's name, and until its first cook each part's method with "Tore
  lägger delarna i en ordning när du börjar laga". Cook mode then writes one order that weaves
  the parts; changing a part writes it again. A part's page has **Ingår i**. New recipe offers
  **Sätt ihop av andra recept**: a name, servings and the recipes to tick, sauces and sides
  first. Everything else (planning, the list, At home, the budget, Done) sees one dinner.
- **Favourites:** the ribbon in the corner of a recipe's page. Starred recipes lead Recipes and the table's recipe book.
- Rows answer hover with a soft background; chrome stays quiet.
- **Pictures** are drawings: the dish as SVG on its plate, put together from the picture bank
  (`docs/specs/kitchen.md`), or the photo from the recipe's own page. No image model is used.

## 16.3 Agent acts; user undoes

Tore's model is **agent acts immediately; the user undoes if wrong** — not
approval-gated proposals. This is a deliberate choice for trust through
visibility + reversibility rather than friction.

Therefore every agent-driven state change must:

1. Produce a **run receipt** (see §7.1 and `docs/specs/run-receipts.md`).
2. Be reversible by a single Undo for at least a short window.
3. Be visible in Capture as a structured diff, not prose.
4. Respect user locks (see §16.6).

A run receipt is mandatory. Prose-only confirmation ("I added milk to the
shop list") is a UI bug.

## 16.4 The diff alphabet

Agent-driven changes render as structured rows with a single-character prefix:

```md
+   added
-   removed
~   changed
?   assumed / uncertain
```

Examples:

```md
+ Grädde
- Pasta
~ Move tacos from Thursday to Friday
? Assume olive oil at home
```

This alphabet is the canonical vocabulary across run receipts, Capture
bubbles, and any other diff surface. Do not invent new prefixes.

## 16.5 Belief state, not booleans

Pantry rows must not render as "in pantry: yes/no". Use the belief vocabulary:

```md
Confirmed at home
Probably at home
Probably missing
Unknown
```

Surface uncertainty inline, not in modals. The receipt review card's
inferred-date amber border is the canonical pattern: a quiet visual hint
beats a confident lie.

In shop rows, items the agent thinks the user already has render with a `?`
prefix and inline copy ("probably at home, last confirmed 12 days ago"). Do
not silently omit them.

## 16.6 User intent outranks the agent

User-set state wears one of these labels:

```md
Locked by you
Edited by you
```

Agent flows must not mutate locked slots/items. When the agent declines to
change something because the user locked it, the run receipt says so
explicitly:

```md
Tore left Friday unchanged because it is locked by you.
```

This is a trust-building detail. Do not omit it.

## 16.7 Backend vocabulary stays out of the user UI

Never expose these terms in any user-facing surface:

```md
KitchenRun
Capsule
Verifier
Artifact
Run
Aggregate
Decider
Pipeline
LLM
Agent
Tool call
Inference
```

Allowed surfaces for these terms: developer/debug views under
Settings → Developer (or dev-only routes). Nothing else.

User-facing copy uses household language: dinner, tonight, leftovers,
shopping list, probably have, already prepped.

## 16.8 Chat is capture, not product

Capture accepts messy input — text, photos, URLs, voice — and produces typed
artifacts (a saved recipe, a run receipt with diffs, a parsed receipt review
card). The agent's text reply is the *fallback*, not the *product*.

If the agent calls tools, the user sees the resulting run receipt with diff
rows. They should not need to read a paragraph to learn what changed.

## 16.9 Uncertainty is visible; precision is honest

Do not invent defaults to hide that the agent didn't know something. The
inferred-date amber border on the receipt review card is the canonical
pattern. The `add_to_shopping_list` tool deliberately does not impute
default units for the same reason.

When the agent is uncertain, render `?`. When it's confident, render no
prefix. When it's wrong, the user undoes.

## 16.10 One primary action per screen

Every screen has exactly one primary action. Secondary actions render as
plain/ghost. If a design has two primaries, one must be demoted before
merge.

Examples of the single primary action per surface:

```md
Bordet    The plate you lean in over: Cook
Plan      Improve plan
Shop      Finish shopping
Capture   Send
Cook      Next step
```

## 16.11 Empty states are operational, not decorative

Empty states must offer a useful next step, not an illustration. The
template is:

```md
[State sentence]
[One-line context]

[Primary action]
[Optional secondary action]
```

See §8 for the canonical empty-state copy for each surface.

## 16.12 Loading states name the work, not the system

```md
✅ Reading recipe
✅ Checking pantry
✅ Building grocery changes
❌ Loading
❌ Please wait
❌ AI is thinking
```

No anthropomorphic copy. No fake precision (no progress bars unless the work
actually has a measurable length).

## 16.13 Errors explain consequence and recovery

Every error must answer: what failed, what state is the system in now, and
what can the user do next.

```md
Could not read the recipe
The page may block scraping.
Nothing was saved.

[Paste text]
[Try again]
```

The "nothing was saved" line — explicit consequence — is mandatory whenever
true. Trust depends on knowing the system didn't half-apply something.

## 16.14 PR checklist (must be true before merge)

```md
□ One primary action on this screen
□ Agent-driven changes produce a run receipt with Undo
□ No backend vocabulary in user-facing copy
□ Pantry/shop uncertainty rendered inline with `?` or belief labels
□ User-locked items are visibly labeled and respected
□ Empty state is operational, not decorative
□ Loading copy names the work, not the system
□ Error copy explains consequence and recovery
□ Touch targets ≥ 44×44px
□ Focus visible without color alone
□ No new top-level nav for backend entities
```

If any line is false, the work is not ready.

