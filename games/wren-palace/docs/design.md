# The Wren Palace: design

> **Moved to the web (2026-11-30).** The owner: "let's move this game out of the Arcade
> launcher and instead make it playable on our Chrononautics website... it makes more
> sense there." The game now lives in the `chrononautics-website` repo at
> `public/wren-palace/` (plain HTML/JS, played at chrononautics.fun/wren-palace/), with
> the same story.json, plates and sounds; it was uninstalled from Arcade. This Godot
> project is kept for reference and **is no longer developed**. The prompts and
> candidate tools for new plates (`art_src/`, [art.md](art.md)) are still the source for
> art: choose here, then convert to WebP for the site. The design below still holds,
> except where it mentions Arcade, Godot, the Windows serif, settings files or
> `%APPDATA%` (the site uses its own fonts and saves in the browser).

The game's single source of truth for *what* we're making. Every session reads it
before building; change it in the same commit as any change to the plan. The owner
approved the pitch, the story and the look on 2026-11-30 ("the images look good. you
totally get it. go ahead and start"), after choosing a text adventure in the
Chrononautics setting, scene pictures from the studio's Flux generator made ahead of
time, click-first play, and an original story
([stack/06](../../../stack/06-making-a-game.md)). Later the same day the owner dropped typing
altogether: "if the typing is optional let's just remove it". There is no parser.

## Pitch
Ottilie Wren is ninety-one and forgetting. For sixty years she was a memory architect:
in mind-time she built a palace out of her family's moments (the house she grew up in,
its summers, its people). Untended now, it is going feral, sliding towards Final
Dissolution, when forgotten memory is gone for good. In a lucid hour she asked her
nurse to "send someone in for the wren". You are the salvager who answers. You have
one long night inside to find what matters, and to decide what to do with it.

**Feel:** a quiet, literary haunted-house mystery, where the haunting is time. Every
room is a riddle with more than one answer, because every room exists at more than one
moment.

## Pillars
1. **Every place has layers of time.** Each location exists *Now* (decayed, its things
   forgotten) and in other moments: *Then* (as it was), and later *Might-be* (a future
   that never came). Exits, things and people differ between layers; the puzzles are
   about carrying what one moment has into another.
2. **Every word that matters is a link.** Clicking a highlighted word offers what you
   can do with it. Exits, the map, the layer buttons and the inventory are all
   clickable. There is no typing and no parser: you can't get stuck guessing a verb.
3. **A book you walk through.** Literary prose in the tone of the Chrononautics novels
   (Ishiguro, Calvino, Le Guin), a painted plate for every place and moment, and a story
   whose ending is a choice about letting go, not a victory.

## Setting (the Chrononautics encyclopedia)
An original story in the owner's setting: mind-time, where consciousness and time are
one landscape; memory palaces, heritage palaces and their ruin; the Forgotten (feral
memories, the Compost, salvagers, memory archaeologists, Final Dissolution,
reclamation); temporal entities (living memories, thought-forms); time-sickness and
anchors; and the four traditions of *The Threshold*: Diver, Dreamer, Anchor, Watcher.
No characters or events from the novels.

## Story
**Characters**
- **You:** a young salvager, unnamed. Slowly revealed as Ottilie's estranged grandchild,
  the child she called "my little wren". The palace recognises you before you do.
- **Ottilie Wren:** never met in person; met as living memories of herself at different
  ages (the young mother, the baker, the woman in the study), and in her handwriting.
- **Quill:** a thought-form shaped like a wren, made of ink, the palace's caretaker: her
  habit of tidying, given wings. Your companion and the game's hint system (talk to it).
  Sharp, fond, frightened of what is under the house.
- **Tobias Wren:** her late husband, a gentle living memory in the conservatory.
- **Mrs Abernathy:** the nurse who sent for you; only in her letter.
- **The feral memories:** moths of glass, a draught that was once a quarrel, and the
  Hungry Draft under the house.

**Acts**
1. **Wren House** (about 14 locations, Now and Then). The house as it was and as it is.
   You learn to Dive into Then, meet Quill, and reach Ottilie's study, where the floor has
   given way to what lies beneath. *(0.1 builds the first eight locations, ending here.)*
2. **The Compost** (about 12 locations, Now and Then). Below the house, the forgotten
   wilderness where her lost rooms have washed up and grown strange. You learn to
   Anchor a moment so it holds still, and to Witness the living memories. You find out
   who "the wren" is.
3. **The Probable Garden** (about 12 locations, Now and Might-be). The futures she never
   lived, still growing. You learn to Dream forward. At its heart is the last door: the
   painted nursery door, which only opens for you.

**Endings** (chosen in the nursery; each one fuller for what you've reclaimed):
- **Reclaim:** carry the reclaimed memories back up and set them in place; the palace
  holds, and in the waking world Ottilie remembers your name.
- **Release:** let the palace dissolve gently, keeping one eternal moment safe in your
  lamp.
- **Inherit:** take the keys and become the palace's keeper yourself.

Nobody "wins". The game's score is **memories reclaimed** (like Zork's treasures):
small restorations that change a room's Now and make the endings fuller.

## Act 1, first eight locations (0.1)
| Location | Now | Then |
|---|---|---|
| The Gate | Fog, the gate, the nameplate. Start here. | (none: "nothing here was loved enough to keep") |
| The Hall | The stopped clock, the collapsed stair. Quill. Learn to Dive at the clock. | Summer; the clock ticks; the stair is whole, so you can go up. |
| The Parlour | Dust sheets, the piano, an empty frame on the mantel. | A birthday tea; the photograph in its frame (take it). |
| The Kitchen | Cold range, glowing jars. | Winter morning, baking; the study key on its hook (take it). |
| The Conservatory | Glass moths swarm the music box; the lamp draws them off. | Tobias listens to the radio: the song that teaches the music box its tune. |
| The Landing | The stairwell is a drop (no way down); the study door has fallen in. | The study door is locked; a painted nursery door won't come into focus. |
| The Library | Blank pages drifting. | Ottilie's ledger, which says where the study key lives. |
| The Study | Her desk; the drawer opens with the key; the letter; the floor gives way. | (locked in Then) |

Reclaimable in 0.1: the photograph (in the parlour's frame) and the song (into the music
box, then played on the parlour piano lid). The slice ends when you read the letter in
the drawer and the floor opens: "To be continued."

## Rules
- **Turns.** Each action you click is a turn. No clock pressure apart from
  drift.
- **Layers.** A location has a Now layer and may have Then or Might-be layers. The layer
  buttons (and `dive`, `now`) shift layers in place, once you've learned the tradition.
  Each layer has its own picture, description, exits and things.
- **Drift (time-sickness).** Every turn outside Now adds one drift; every turn in Now
  takes two away. At the limit (20) you're pulled back to Now where you stand, and any
  *memory-things* you took from another layer fall back into their moments (back where
  you found them). A setback, never a death. The meter is always on screen, with a
  number as well as a bar.
- **Memory-things.** Things taken in Then are faintly lit (marked in the inventory).
  They can be used in Now, which is how most puzzles work.
- **Reclaiming.** Putting a memory back where it belongs reclaims it: the room's Now
  changes, Quill notices, the count goes up. A reclaimed memory-thing is safe from drift.
- **Quill's hints.** Talking to Quill gives a hint for the next step.
- **No dead ends, no deaths.** Nothing can be lost for good; anything needed is either
  kept or returns to where it was found.

## Player verbs and controls
The mouse only ([stack/03](../../../stack/03-gdscript.md)); no typing.

| Verb | Mouse |
|---|---|
| Look at, take, open, read, listen, touch, talk to... | Click a highlighted word, then an action |
| Go somewhere | Click a direction in the text, or the compass |
| Travel to a visited place | Click it on the map |
| Use a thing on another | Click it in the inventory, then click the other |
| Shift layer | The Now and Then buttons |
| Look around again | The Look button |
| Inventory, journal, map | Always on screen / buttons |
| Menu (pause, settings, quit) | Menu button (Esc is its shortcut) |

Every action you take is echoed in the text as a short line ("> Take the brass key"),
so the page reads as a story of what you did.

## Progression and structure
Three acts of locations with puzzles that gate progress, each act teaching a tradition.
The game saves itself after every turn (one story, Continue on the title).

## Content scope (1.0)
- About 40 locations across 3 areas; about 70 scene plates (one per location layer),
  plus the title and endings.
- 4 traditions (Dive, Anchor, Witness, Dream), learned in that order across the acts.
- About 30 things to carry; about 20 memories to reclaim.
- 6 living memories and Quill to talk to; 3 endings.
- About a dozen verbs, offered only where they make sense.
- About 12 synthesised effects; music from the owner (a title theme and one per area).
- Length: 2 to 4 hours.

## Milestones
- **0.1 (done, 2026-11-30):** the engine and Act 1's first eight locations, Wren House.
  Released to Arcade, then moved to the website.
- **Part two (done, 2026-11-30, on the website):** Act 2, the Compost: eight places, 14
  plates, Anchor and Witness, three more memories, the reveal that you are the wren.
  The story jumped straight from the study floor into the Compost, so the rest of Act 1
  (attic, cellar, garden, the nursery tease) moves to a later update as optional side
  rooms with their own memories to reclaim.
- **Part three (done, 2026-11-30, on the website):** Act 3, the Probable Garden: eight
  places (arch, beds, lawn, orchard, pond, hedge, hilltop, nursery), 17 plates, Dream
  (the Might-be layer, learned by blowing Tobias's dandelion clock), three more memories
  (the glass apple, the tenth-birthday letter, the photograph "All of us. After." that
  opens the painted nursery door), and the three endings, each with lines that appear
  only for what you reclaimed. Part two now flows straight into part three, as part
  one does into part two. The story is complete from start to end.
- **Side rooms (done, 2026-12-01, on the website):** Wren House's attic (a cereal-box
  model of the house, its nursery room drying in Then: blow on the paint), walled
  garden (behind the conservatory's brambles, open in Then: the label from the apple
  tree Tobias planted the day Edmund was born) and cellar (flooded in the Now: the
  snow-day jar, too cold to hold without Tobias's gloves from the garden). Three more
  memories, 11 in all, each with lines in the endings. A rope of roots from the Spill
  up to the study and the root arch back to the nest join the whole palace up, so
  players already in parts two and three can come back for them; the map gained a
  tab for each area.
- **Epilogue and proof-read (done, 2026-12-01):** each ending has an "Afterwards" page
  with its own plate, fuller for what you reclaimed; a place's picture can now be a
  rule (the walled garden shows its tree once restored); the whole text was
  proof-read (ages and years made consistent, curly quotes, multi-paragraph speech).
- **Then:** music, when the owner's Suno tracks are ready.

## Art direction
Painted plates from the studio's Flux generator ([art.md](art.md)), made ahead of time
and chosen by hand from several candidates, never generated while playing. One style
for all of them: painterly, oil texture, indigo, slate blue, amber lamplight and pale
gold, quiet and melancholy, no people (people are told in the text). Now plates are
moonlit and decayed; Then plates are warm. Flux can't redraw the *same* room exactly,
so each room's key objects (the clock, the staircase) are named in both prompts and
the layers read as one place misremembered, which suits the setting.

Everything else is drawn in code: the page, the map, the compass, the layer buttons,
the drift meter. A dark ink-and-paper interface with a serif face (the Windows system
serif, Georgia, loaded as a system font, not shipped).

## Audio direction
Quiet. Synthesised effects: a soft page turn, a deep shimmer on shifting layers, a
chime on reclaiming. The owner's Suno music (a title theme, then one track per area)
when ready. No voice.

## Targets
- Platform: Windows 10/11, launched from Arcade. Mouse only.
- Rating: everyone. Themes of ageing, memory loss and grief, handled gently.
- Performance: trivial; plates load one at a time.
- Save and settings: `%APPDATA%\BinaryBlender\TheWrenPalace\`. Saved every turn.

## Out of scope
Generating pictures while playing; any network use; combat; timed puzzles; mazes;
hunger or light-source timers; deaths; typing or a parser of any kind; voice.

## Risks and open questions
- **Click menus must stay short:** a thing offers only the verbs it answers to, so
  menus never become a list to brute-force. Every puzzle has a hint from Quill, and the
  walkthrough test proves the whole slice can be finished.
- **Layer consistency** of the plates: chosen by hand; the text describes what matters.
- **Writing volume:** about 40 locations of good prose, written per act and proof-read.
- Open: music. (Might-be drifts exactly like Then: decided in part three.)
