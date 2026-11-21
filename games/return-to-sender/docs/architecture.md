# Return to Sender: architecture and team contract

Six workstreams build this game in parallel, each in its own git worktree and
branch. This page is the contract between them. **If you need something outside
your folders, don't edit it: say so in your report** and the integrator (the lead
session) will make the change on `main`.

## Folders and owners

| Workstream | Owns (only edit these) |
|---|---|
| **lead** (integrator) | `project.godot`, `autoload/game.gd`, `autoload/db.gd`, `tests/run_tests.gd`, this file, `tools/blender/` |
| **art-characters** | `art_src/characters/`, `art/characters/` |
| **art-environments** | `art_src/environments/`, `art/environments/` |
| **battle** | `scripts/battle/`, `scenes/battle/`, `data/party.json`, `data/skills.json`, `data/enemies.json`, `data/encounters.json`, `data/items.json`, `data/parts.json`, `data/chips.json`, `tests/test_battle*.gd` |
| **world** | `main.tscn`, `scripts/world/`, `scenes/world/`, `scripts/*.gd` (the old prototype: retire or move it), `tests/test_world*.gd` |
| **story** | `docs/story/`, `data/events/`, `data/areas/`, `data/config.json`, `tests/test_story*.gd` |
| **ui-audio** | `scripts/ui/`, `scenes/ui/`, `audio/`, `autoload/audio.gd`, `tests/test_ui*.gd` |

Everything is relative to `games/return-to-sender/`. Tests: add `tests/test_<yours>.gd`
(see `tests/run_tests.gd`); `tools\check.ps1` runs them all.

## Autoloads (registered in project.godot)

- **`DB`** (`autoload/db.gd`): read-only data from `data/` and art manifests. `DB.party`,
  `DB.enemies`, `DB.encounters`, `DB.skills`, `DB.items`, `DB.parts`, `DB.chips`,
  `DB.config`, `DB.area(id)`, `DB.event(id)`, `DB.art(name)`.
- **`Game`** (`autoload/game.gd`): everything that survives a scene change or a save,
  plus scene flow. Read the file; the API is commented. Rules (stats, XP curve,
  damage) are **not** here: they live in `scripts/battle/rules.gd` (battle owns it).
- **`Audio`** (`autoload/audio.gd`): `Audio.music(id)`, `Audio.sfx(id)`. Missing ids
  are silently ignored, so anyone can call them before the sounds exist.

## Scene flow

```
main.tscn (boot) -> TITLE_SCENE -> Game.new_game() / Game.load_game(slot)
  -> Game.goto_area(id, entry)  -> AREA_SCENE builds the area from data/areas/<id>.json
  -> touch a field enemy / event "battle" -> Game.start_battle(encounter, opts) -> BATTLE_SCENE
  -> Game.end_battle(result) -> back to the area at the saved position
```

Scene paths are constants in `game.gd`: `res://scenes/ui/title.tscn`,
`res://scenes/world/area.tscn`, `res://scenes/battle/battle.tscn`. Each owner makes
its scene; until it exists, `Game` falls back sensibly.

## Art

Everything visible is a **cut-paper piece**: a standing card with a pale cut edge and a
drop shade, rendered from a Blender model (`tools/blender/`, see its README) or painted
as SVG. Art files go in `art/<characters|environments>/`, and each folder has a
`manifest.json`:

```json
{
  "stamp":      {"file": "res://art/characters/stamp_walk.png", "height": 1.55, "frames": 8, "fps": 12, "anims": {"idle": [0, 0], "walk": [0, 7]}},
  "depot":      {"file": "res://art/environments/depot.png", "height": 5.5},
  "battle_bg_yard": {"file": "res://art/environments/battle_yard.png", "height": 9.0}
}
```

- `height` is metres in the world. A sheet with `frames` > 1 is one horizontal strip
  of equal frames; `anims` maps a name to `[first, last]` frame.
- Art faces **right** by default. Mirroring is the game's job (`set_mirrored`), so
  never ship left-facing duplicates.
- `DB.art(name)` returns `{}` for a name nobody has made yet. The world and battle
  code must then draw a labelled placeholder card, so content can name art before it
  exists.

### Art list for Chapters 1 and 2 (names are the contract)

**Characters** (`art-characters`). Party: `stamp`, `howie`, `mercy`. NPCs: `grader` (road-paving
bot), `signal` (radio-relay AI: a mast with a face screen), `lollipop` (school crossing-guard
bot), `lawnbot_npc` (friendly mower), `prim` (HOA chairman bot: tall, prim, clipboard arm).
Enemies: `scrap_rat`, `stray_drone`, `tick` (landmine crawler), `rustler` (scavenger with a
magnet arm), `sentry_turret`, `reclaimer` (Ch1 boss, reassembles from scrap), `lawn_bot`,
`sprinkler_sentinel`, `watch_bot`, `prim_boss` (Ch2 boss).

**Environments** (`art-environments`). Sky and far layers: `sky_dusk`, `halo`, `sun`,
`skyline_far`, `skyline_near`, `scrap_heaps`, `suburb_far`. Chapter 1: `depot`,
`depot_interior_wall`, `shelf`, `sorting_machine`, `fence`, `barrel`, `tires`, `sign_depot`,
`titan_head`, `road_sign`, `wrecked_car`, `bridge_broken`, `rubble_pile` (smashable),
`gate_slot` (flat-pack gate), `relay_tower`, `generator`, `crate`. Chapter 2: `house_a`,
`house_b`, `house_c`, `picket_fence`, `mailbox`, `lawn_patch`, `tree_dead`, `school`,
`playground`, `community_center`, `hedge`, `street_lamp`. Battle backgrounds:
`battle_yard`, `battle_road`, `battle_tower`, `battle_suburb`. Ground textures:
`ground_dirt`, `ground_asphalt`, `ground_lawn` (tileable).

## Data formats

All JSON. Ids are `snake_case`. Unknown keys are ignored, so add fields freely.

### `data/areas/<id>.json` (story writes, world builds)

```json
{
  "id": "depot_yard", "name": "Depot Seven: Yard", "chapter": 1,
  "music": "depot", "backdrop": "rust_dusk", "ground": "ground_dirt",
  "bounds": [-13, -2.6, 23, 2.4],
  "camera": {"x_min": -9, "x_max": 19},
  "entries": {"start": [-5, 0.3], "from_road": [21, 0.0], "from_depot": [-6, -1.6]},
  "pieces": [{"art": "depot", "pos": [-6, -4.6], "mirror": false, "block": 0}],
  "actors": [{"id": "howie", "art": "howie", "pos": [7, -1.2], "mirror": true, "block": 1.3,
              "verb": "Talk", "radius": 2.7, "event": "ch1.howie_meet", "unless_flag": "howie_joined"}],
  "exits": [{"pos": [22.8, 0], "radius": 1.2, "to": "ashfall_road", "entry": "from_yard",
             "requires_flag": "howie_joined", "locked_event": "ch1.not_yet"}],
  "enemies": [{"id": "yard_rats", "art": "scrap_rat", "encounter": "rats_pair", "pos": [14, 1.0], "patrol": 3.0}],
  "triggers": [{"id": "first_look", "pos": [0, 0], "radius": 2.0, "event": "ch1.first_look", "once": true}],
  "on_enter": "ch1.yard_enter"
}
```

Positions are `[x, z]` in metres (y is always the ground). x runs along the path, z is
depth (negative = further away). `block` is a radius Stamp can't walk into. `if_flag` /
`unless_flag` work on actors, pieces, enemies, triggers and exits. A defeated field enemy
sets the flag `defeated.<area>.<enemy id>` and stays gone. Backdrop presets (`rust_dusk`,
`suburb_noon`, `tower_night`, ...) are defined by world.

### `data/events/<chapter>.json` (story writes, world runs)

`{"ch1.howie_meet": [command, ...], ...}`. Commands run in order:

| Command | Meaning |
|---|---|
| `{"say": "HOWIE", "text": "..."}` | a dialogue line (`"portrait"`: optional art name) |
| `{"choice": [["Text", "event.id"], ...]}` | pick one; runs that event, then continues |
| `{"flag": "name"}` / `{"unflag": "name"}` | set or clear a story flag |
| `{"if": "flag", "then": [...], "else": [...]}` | branch (`"if": "!flag"` negates) |
| `{"join": "mercy"}` / `{"leave": "mercy"}` | party changes (shows a banner) |
| `{"give": "item_id", "count": 1}` / `{"take": ...}` | items, parts or chips (by id lookup) |
| `{"scrap": 25}` | add (or remove, if negative) Scrap |
| `{"battle": "encounter_id", "lose": "gameover"}` | fight; `"lose": "continue"` for scripted losses |
| `{"goto": "area_id", "entry": "name"}` | change area |
| `{"move": "actor_id", "to": [x, z], "time": 1.0}` | walk an actor (`"player"` for Stamp) |
| `{"face": "actor_id", "dir": "left"}` | turn |
| `{"wait": 0.5}`, `{"shake": 0.4}`, `{"fade": "out"}` / `{"fade": "in"}` | staging |
| `{"sfx": "id"}`, `{"music": "id"}` | sound |
| `{"title": "Chapter One", "subtitle": "The Last Parcel"}` | chapter card |
| `{"heal": "all"}`, `{"save": true}` | repair the party; open the save prompt |
| `{"show": "actor_id"}` / `{"hide": "actor_id"}` | toggle an actor in this area |

Unknown commands are logged and skipped.

### `data/config.json` (story)

`{"start_area": "depot_interior", "start_entry": "start", "start_event": "ch1.opening"}`

### Mechanics data (battle owns the format; this is the outline)

- `party.json`: per robot id: `name`, `title`, `class`, `art`, `base` stats, `growth`,
  `skills`, `field` ability, part `slots`.
- `skills.json`, `enemies.json` (stats, skills, AI, `chip` dropped, `scrap`, `xp`, `art`),
  `encounters.json` (`{"rats_pair": {"enemies": ["scrap_rat", "scrap_rat"], "background": "battle_yard", "music": "battle", "can_flee": true}}`),
  `items.json`, `parts.json`, `chips.json`.

Encounter ids the story can use in Chapters 1 and 2: `rats_pair`, `rats_trio`,
`drone_single`, `drones_pair`, `ticks_swarm`, `rustler_rats`, `rustlers_pair`, `turret_post`,
`reclaimer_boss`, `lawnbots_pair`, `sprinkler_lawnbot`, `watch_patrol`, `watch_squad`,
`prim_boss`, `tutorial_rat` (one weak rat, can't lose).

Item ids the story can give: `oil_can` (heal), `spare_cell` (Charge), `coolant` (Heat),
`patch_kit` (revive), `scrap_bomb` (damage); parts `magnet_hand`, `reinforced_chassis`;
chips `chip_first_strike`, `chip_counter`.

## Story premise (story expands; everyone keeps to it)

Thirty-eight years ago, on evacuation day, a nine-year-old girl, **Ivy Marsh**, was sent
down to the Vaults with her mother. Her father, an engineer, was assigned to the Halo.
She posted him a letter at Depot Seven, the last day the post ran. The shuttle left
before the pickup. Stamp (Courier Unit 7) powers back on in the dark depot, finds the
parcel on the shelf, and does what couriers do. Stamp never opens mail; the player
learns what's inside only at the very end. Ivy is now 47 and alive in the Vaults
(Chapter 6). Her father is old and alive on Halo-3 (the ending). The Reclaimer hunts
deserters, and Howie is one.

## Rules for every workstream

- Read `AGENTS.md` (repo root) and `docs/return-to-sender/concept.md` (repo root). Compatibility renderer;
  keep it fast on the Iris Xe.
- `preload` constants, not `class_name`. Static types where known.
- Before you report: `tools\check.ps1` passes in your worktree, and you have **looked at
  recorded frames** of what you built (`--write-movie`; see AGENTS.md).
- Commit to your branch in the house format (haiku + summary + `Co-Authored-By:`).
  Don't push; the lead merges.

## Chapter 3: The Drowned Mall (contract addendum, round 3)

The same rules as above. These names are the contract between the six workstreams.

**Story beats** (from the bible, with one change): a flooded shopping centre
whose host AI, **Valued Customer**, can't stop greeting and upselling. Mannequin
security. **Pick**, a salvage crab, haggles, follows at a distance and pockets
things, then **joins the party at the end of Chapter 3** (moved up from Ch4; story
updates the bible's Ch4 to match). Under the mall, the service tunnels to the
Vaults are sealed from below; Stamp reads the parcel's return address (VAULT
TWELVE) and says nothing yet. The Reclaimer returns once, rebuilt from mall parts.
About an hour of play, 6 or 7 areas, ending with a hook into Chapter 4 (No-Man's
Orchard).

**New mechanics**
- **Wade** (Howie's second field ability): deep floodwater blocks the party
  unless **Howie leads** (leader switching already exists). Areas mark it with
  `"requires": "wade"` on pieces, exits or actors, or with a `"water"` list of zones
  (`{"x": [from, to], "z": [from, to], "depth": "deep" | "shallow"}`; shallow is
  only cosmetic and slows walking a little).
- **Dig** (Pick's field ability, once Pick joins): `"requires": "dig"` on actors
  (buried caches and hidden passages; they read as a dirt or rubble mound).
- **Flat pieces**: a manifest or piece key `"flat": true` lays the art on the
  ground (water surfaces, puddles, rugs) instead of standing it up.
- **Shops**: the event command `{"shop": "shop_id"}` opens the shop screen.
  `data/shops.json` (battle owns it):
  `{"customer_service": {"name": "...", "greeting": "...", "stock": ["oil_can", ...]}}`.
  Prices come from a `"price"` (in Scrap) on each item, part or chip. Selling is
  allowed at half price.
- Backdrop presets: `mall_flooded` (indoor, skylights letting in grey daylight,
  dripping, still water, dead neon), `mall_lot` (outdoor flooded car park at
  overcast noon), `mall_tunnels` (dark service tunnels, emergency lights).

**Party:** `pick` (salvage crab; field `dig`; a rogue: fast, steals, strips parts). Howie
gains the field ability `wade`.

**Art: characters.** Party: `pick` (+ `pick_portrait`). NPCs: `valued_customer` (the
mall's host AI as a cheerful kiosk with a screen face; + portrait), `mop` (an old janitor
bot who keeps mopping the flood; + portrait), `coin` (a fountain-maintenance bot that
counts wishing-fountain coins; + portrait). Enemies: `mannequin_guard`, `cart_stray`
(a feral shopping-cart bot), `ad_drone` (a hovering advert screen), `sump_crawler` (a
pump-leech from the flooded basement), `security_kiosk` (stationary), `reclaimer_mk2`
(the Reclaimer rebuilt with mall parts: mannequin arms, a cart chassis, a shop sign),
`valued_customer_boss` (Ch3 boss: the host AI unleashed, a towering display of screens,
price tags and escalator treads).

**Art: environments.** `mall_facade` (the dead mall entrance with a fallen sign),
`shopping_cart`, `lamp_post_lot`, `store_front_a`, `store_front_b`, `store_front_c`
(generic shop fronts with shutters, no readable text), `food_counter`, `escalator`,
`mall_fountain`, `kiosk`, `mannequin_display`, `planter`, `clothing_rack`, `cinema_marquee`,
`vault_door` (a sealed round blast door), `dig_mound`, `mall_back_wall` (tileable interior
wall with skylight band), `water_surface` (flat, tileable murky water with reflections
painted in), `ground_mall_tile` (tileable), plus battle backgrounds `battle_mall`,
`battle_foodcourt`, `battle_mall_boss`. Also built: `tunnel_back_wall` (service-tunnel
interior wall) and `food_table` (food-court table and stools). An interior wall's art height
should match its preset's `ceiling_y` (see art_src/environments/README.md).

**Encounters** (battle defines; story uses): `carts_pair`, `carts_herd`, `mannequins_pair`,
`mannequin_ads`, `ads_trio`, `sump_pair`, `sump_mannequin`, `kiosk_post`,
`reclaimer_mk2_boss`, `customer_boss`.

**Items, parts, chips** story can give (battle defines, with prices): items `mall_soda`
(Charge), `gift_card` (sell it for Scrap), `foam_patch` (revive); parts `cart_wheel`
(speed), `mannequin_arm` (power); chips `chip_haggle` (shop discount), `chip_wade_guard`.

**Audio ids**: music `mall` (muzak gone wrong, echoing), `mall_tunnels`, `customer_boss`
(a cheerful jingle turned sinister), `shop`; sfx `chime` (mall PA), `splash`, `wade`, `dig`,
`register` (cash register), `pa_static`, `coin`.

**Ownership** is as in the table at the top. The shop screen (`scenes/ui/shop.tscn`,
emits `closed`) belongs to ui-audio; the `shop` command, flat pieces, water zones,
wade and dig belong to world; `data/shops.json` and prices belong to battle.

### Chapter 3 engine details, as built (world)

The full, authoritative key list is the comment at the top of
`scripts/world/area.gd`. In short:
- **Leader switching:** Tab / R / pad Y (`switch_leader`) rotates `Game.party`;
  the HUD marks the leader with ▸. The first two in that order start battles,
  so changing the leader changes who fights first. Switching is blocked while
  wading.
- **Water zones** also take `"art"` (default `water_surface`) and `"draw"`
  (`false` when the area lays its own flat water pieces there). Riders hop onto
  Howie's back to cross deep water.
- **Flat pieces** take `size`, `tile`, `shape` (`"rect"`, or an uneven puddle by
  default for water art) and `depth` (picks the water tone).
- **Dig** actors take `gives` (`"item_id"` or `["item_id", count]`), `scrap` (n) and
  `reveals` (actor ids kept hidden until dug up); dug mounds set
  `cleared.<area>.<id>`.
- **Shop scene interface:** the world sets `shop.shop_id = "<id>"` before
  `add_child`, pauses the tree, and awaits the scene's `closed` signal.
