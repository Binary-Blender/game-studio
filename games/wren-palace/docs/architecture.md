# The Wren Palace: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

The story is data (`data/story.json`); one rules class reads it and answers actions
(`scripts/story/world.gd`); the screens only turn clicks into actions and show the
result. Adding a room or a puzzle is usually a data change and a walkthrough step.

## Scenes and autoloads
| Name | What it owns |
|---|---|
| `Settings` (`autoload/settings.gd`) | Fullscreen, master/music/effects volume, text size, calm effects; `user://settings.cfg`. From Rustline. |
| `Controls` (`autoload/controls.gd`) | The optional shortcuts (Esc, F11); each duplicates an on-screen button. |
| `Audio` (`autoload/audio.gd`) | Sounds by id from `audio/manifest.json`; music when the owner's tracks arrive. From Rustline. |
| `Saves` (`autoload/saves.gd`) | The story in progress, `user://saves/story.json`. |
| `main.tscn` (`scripts/main.gd`) | Swaps the title and the play screen; Esc and F11; demo arguments. |
| `scripts/ui/title.gd` | Continue, Begin (asks before beginning again over a story), Settings, Quit. |
| `scripts/game.gd` | The play screen: picture, moment buttons, drift meter, compass, carried things, the page of linked text, the verb menu, the map/journal/menu/end cards. |
| `scripts/ui/map_view.gd` | The map, drawn in code; a click on a visited room travels there. |
| `scripts/ui/settings_panel.gd`, `style.gd` | The settings card; the palette, the serif (Georgia as a SystemFont) and builders. |

## The rules (`scripts/story/world.gd`)
State: the room and its moment (`layer`: `now` or `then`), carried items, where every
item is (`places`: `room:layer`, `inv` or `gone`), flags, known traditions (`dive`),
journal notes, reclaimed memories, visited rooms, drift, turns, the ending, and the page
(`log`: each action's echo and text, and where you were after it).

Every player action is one `do_action(dict)`: `look`, `go`, `travel` (the map: the
shortest way through visited rooms in this moment), `shift` (change moment), `verb`
(on a thing, a person or an item), `use` (a carried item on something), `hint` (talk to
Quill). Each returns BBCode for the page; links are `[url=t:<id>]` (a thing) and
`[url=g:<dir>]` (an exit). `verbs_for(id)` lists what a click on a thing offers. Each
action except `look` is a turn: drift +1 outside Now, -2 in Now; at `drift_max` you're
pulled up to Now and unreclaimed memory items go back to their `home`.

## Story data (`data/story.json`)
- `start`: room, layer, items, notes, the intro.
- `verbs`: every verb and its menu label, in menu order.
- `notes`: journal entries `{title, text}`. `items`: `{name, look, memory, home, taken,
  take_if, take_no, verbs}`. `people`: who goes with you (Quill), with `if`.
- `rooms.<id>`: `name`, `map` cell and `floor` (for the map), `dive_no` (said when there's
  no Then), and one block per moment (`now`, `then`) with `image`, `text` (strings, or
  `{if, text}`), `exits`, `blocked` (direction -> why not), `enter` (a rule run on
  arrival), and `things` (`{name, if, <verb>: rule, use:<item>: rule}`).
- **Markup:** `[shown words|thing]` links a thing, `[shown words|>north]` an exit.
- **A rule** is a string, a `{if, say, do}`, or a list of them (the first whose `if`
  holds). **Conditions:** space-separated `flag:x has:item here:item know:dive
  visited:room reclaimed:id layer:then`, `!` negates. **Effects** (`do`): `set:` `clear:`
  `give:` `lose:` `learn:` `note:` `reclaim:` `sound:` `go:<dir>` `end:<id>`.

`tests/test_story.gd` checks that every link, exit, picture, note and item named in the
data exists, in the moment it's used.

## Saves
`user://saves/story.json`: `{"version": 1, "story": World.to_dict() or null}`, written
after every action: `.tmp` then renamed, the previous kept as `.bak` (loaded if the main
file is damaged), a damaged file set aside as `.damaged-<time>`. `World.from_dict` fills
every missing field from a fresh start and refuses an unknown room. Demos save to
`user://demo_saves/`, tests to `user://test_saves/`.

## Art and sound
Scene plates: [art.md](art.md). Sounds: `audio/src/make_audio.py` (numpy, fixed seeds)
writes `audio/sfx/*.wav`: click, page, take, shift, chime, reclaim.

## Demo arguments
| Argument | What it shows |
|---|---|
| `--demo-steps=N` | The play screen after the first N walkthrough actions (`scripts/story/walkthrough.gd`). |
| `--demo-screen=map\|journal\|menu\|settings` | With `--demo-steps`: that card open. |
| `--demo-screen=confirm\|settings` | Alone: the title's "Begin again?" or its settings card. |
| `--demo-holding=ITEM` | Holding a carried thing, ready to use it. |
| `--demo-verbs=ID` | The verb menu for a thing, open. |
| `--demo-text=large` | Large text for this run. |

## Tests
| File | What it proves |
|---|---|
| `tests/test_story.gd` | The data holds together; the walkthrough through the rules, with each step offered as a click would; drift and its setback; saves load, fill defaults and refuse nonsense. |
| `tests/test_main.gd` | The whole walkthrough through the play screen's click handlers (links, verb menus, compass, moment buttons, carried things, the map) to the end card; Continue; Begin again asks; the cards and Esc; holding and right-click. |
| `tests/test_settings.gd` | Settings save, load, clamp and fall back. |
| `tests/test_controls.gd` | Every keyboard shortcut also has an on-screen button, and no key does two things. |
