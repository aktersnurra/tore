# Draw foods

The household keeps some things that no picture in Tore fits; their names are at the end of this
message. Read `picture_bank` first: its `how` says how a food is drawn.

For each name:

- If one of `foods` is plainly a picture of it after all, leave it.
- If several of the names are the same kind of thing (two brands of dish soap), draw it once.
- Otherwise draw it as `how` says and save it with `draw_food`, with every name it's for in
  `shown_on`. Every household sees the picture, so it shows the kind of thing and never a brand.

When a save is refused, fix what the answer names and send it again. Do nothing else.
