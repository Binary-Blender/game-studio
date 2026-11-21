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

## Chapter 4: No-Man's Orchard (contract addendum, round 4)

The same rules as above. These names are the contract between the six workstreams.
Lessons from round 3: commit after every milestone; wrap every Godot or Blender run in
`flock /tmp/claude-1000/gpu.lock` and `timeout`; give variables assigned from untyped
expressions an explicit type (`var x: Array = ...`, not `:=`), because a branch that
parses on its own can fail to parse on main.

**Story beats** (from the bible): the party climbs out of the service tunnels into the
old front line. Apple trees grow in a minefield, tended by farm bots that step
exactly between the mines. **The Line** and **the Other Line** are still dug in a
hundred metres apart. Nobody has fired a rifle in years, but nobody remembers how to
stop, because an automated fire-control computer in the middle still shells no-man's
land on schedule for both sides. Stamp is a courier, so the chapter's heart is
**deliveries**: carrying messages (and, at the end, a bushel of apples) between two
trenches that won't talk to each other. Pick digs safe paths under the minefield and
haggles with both Lines in turn. Howie walks an orchard he remembers without apples
(he fought here). Beating **Fire Control** stops the shelling and a ceasefire follows,
with a picnic. Then the "something fast" from the Foundry arrives: **Widow**, a hunter
drone, tests them in a short fight, withdraws, and is clearly curious. The chapter
ends with the road to the Foundry ("To be continued / Chapter Five: The Foundry").
About an hour of play, 7 areas.

Cast (story writes voices; art draws them):
- **Bushel**: an old orchard bot on stilt legs, gentle, counts apples, and has never
  stepped on a mine in 38 years. It sells apples from a cart.
- **Corporal Hatch** (the Line): a squat mortar bot, gruff and bored, still saluting.
- **Lieutenant Vane** (the Other Line): a tall, thin sniper bot, very formal, lonely.
- **Fire Control**: the boss. A bunker computer with a plotting table for a face and
  a battery of guns. It schedules the barrage and can't see that the war ended.
- **Widow**: a sleek, fast, eight-legged Foundry hunter drone with one red eye-slit.
  Quiet and exact. Ch4 only introduces her. She deserts in Ch5.

**Areas (story writes, world builds), in order:** `orchard_edge` (the ladder comes up
here; first trees; meet Bushel), `orchard_rows` (the minefield tutorial: scan, then
walk around the marked mines; Bushel shows a safe line), `line_trench` (Corporal Hatch
and the Line's quartermaster), `no_mans_land` (craters, wire, mines, shelling, and
Pick's tunnels: dig actors that open short underground shortcuts), `other_trench`
(Lieutenant Vane), `fire_control` (the bunker interior and the boss),
`orchard_gate` (the ceasefire picnic, Widow, and the road east). The Ch3 ending
(`ch3.json`, the ladder) must now take the party to `orchard_edge`. Do it the same
way Ch2's ending leads into `mall_lot`.

**New mechanics**
- **Mines** (world): area key `"mines": [{"id": "m1", "pos": [x, z]}, ...]`. Mines
  are hidden until **scanned**: Mercy's scan, while she is in the party, reveals
  every mine within `SCAN_RANGE` and draws a `mine_marker` flag on it. A revealed
  mine is a blocker the leader walks around. Stepping on an unrevealed mine (within
  0.55) sets it off:
  - sfx `mine_blast`, a camera shake and a paper-scrap burst
  - every party robot loses 10% of its max Integrity, but never drops below 1
  - the party is pushed back to the last safe position
  - the mine is spent: flag `mine.<area>.<id>`
  - no battle starts, and it never softlocks
  Optional per-area `"mine_hint"`: the event to run the first time a mine goes off.
- **Shelling** (world): area key `"shelling": [{"x": [a, b], "z": [c, d], "period": 7.0,
  "until_flag": "fire_control_beaten"}]`. While the leader is inside a zone and the
  flag isn't set:
  - every `period` seconds, a `shell_whistle` plays and a shadow target grows on the
    ground where the leader stands
  - 1.6 s later, the shell lands: `mine_blast` and the same damage and push as a mine
    if the leader is still within 1.4
  - stepping away in time avoids it
  - craters are cosmetic
- **Deliveries** (story data, ui-audio log): `data/deliveries.json`. Story owns it:
  `{"<id>": {"title": "...", "from": "Corporal Hatch", "to": "Lieutenant Vane",
  "start_flag": "...", "done_flag": "...", "text": "one line about it"}}`. It's the
  Courier's Log. Events give or take the matching key items; nothing else is needed
  in the engine. Ch1–3 deliveries can be added in hindsight (the parcel itself is the
  first entry: start flag `game_started` or whatever Ch1 sets first, done never).
- **Battle: dug in** (battle). Trench enemies can start **dug in**: plating ×2 and
  immune to Pick's Snatch. Howie's Smash, a Scrap Bomb or any "Perfect" hit flushes
  them out for the rest of the fight. Show it with a sandbag badge.
- **Battle: retreat** (battle). An encounter key `"retreat_at": 0.5` ends the fight as
  a win when the named boss drops to that fraction of Integrity. It plays the boss's
  `retreat_line` and gives full rewards. Widow uses it.
- **Fire Control** (battle). It telegraphs **RANGING SHOT** (marks one robot), then
  next turn a **BARRAGE** that hits the whole party. Guarding halves it. A Perfect
  guard by the marked robot cancels it. Two **gun battery** adds can be destroyed to
  weaken the barrage.
- Backdrop presets (world): `orchard` (outdoor, low golden late-afternoon light,
  long shadows, drifting pollen or dust, the Halo faint in the sky), `trenches`
  (outdoor, overcast, smoke on the horizon, distant flashes until the ceasefire),
  `bunker` (interior, low concrete ceiling, `ceiling_y` 4.0, green CRT glow, red
  alert lamps).

**Party:** no new robot. Field abilities stay the same. Mercy's scan now also finds
mines.

**Art: characters.** NPCs:
- `bushel` (+ `bushel_portrait`)
- `corporal_hatch` (+ portrait)
- `lieutenant_vane` (+ portrait)
- `line_soldier` (a generic trench bot NPC; tint it for either side)

Enemies:
- `crow_drone` (a scavenger scout drone with tattered black-paper wings)
- `mortar_bot` (dug-in mortar; small)
- `wire_crawler` (a barbed-wire-laying crawler)
- `scarecrow_sentry` (an orchard scarecrow with an old rifle turret)
- `mine_layer` (a tractor that seeds mines)
- `gun_battery` (Fire Control's add: a gun pod)
- `fire_control_boss` (+ portrait)
- `widow` (+ portrait)

Party robots need no new art.

**Art: environments.**
- Trees and props:
  - `apple_tree_a`, `apple_tree_b` (gnarled, laden with red apples)
  - `apple_crate`, `bushel_cart` (Bushel's apple cart)
  - `mine_marker` (a little red flag on a wire stake)
  - `mine` (a half-buried disc; small)
- Trenches:
  - `sandbags`, `barbed_wire`, `trench_wall` (a tileable sandbag and timber trench wall,
    for the back of the trench areas)
  - `burnt_tank`, `watchtower`
  - `crater` (flat)
- Fire Control: `fire_control_bunker` (the exterior: a concrete pillbox with gun slits)
  and `bunker_back_wall` (interior wall, height matching `ceiling_y` 4.0)
- Ground: `ground_orchard_tile` and `ground_mud_tile` (both tileable)
- `picnic_blanket` (flat)
- Battle backgrounds: `battle_orchard`, `battle_trench`, `battle_fire_control`

**Encounters** (battle defines; story uses): `crows_trio`, `crows_scarecrow`,
`mortar_pair`, `wire_pair`, `mortar_wire`, `minelayer_post`, `fire_control_boss`,
`widow_skirmish` (Widow alone, `retreat_at` 0.5, `lose: "continue"` is NOT used; a
normal fight).

**Items, parts, chips** story can give (battle defines, with prices):
- items: `apple` (small Integrity heal), `cider_cell` (Charge), `field_dressing` (revive),
  and key items `sealed_orders` and `white_flag`, which can't be sold (`price` 0,
  `"key": true`)
- parts: `trench_plate` (plating), `pruning_hook` (power)
- chips: `chip_sandbag` (start each fight guarding), `chip_steady_hands` (a wider
  sync ring)

**Shops** (battle, `data/shops.json`): `bushel_cart` (apples, cider) and
`quartermaster` (the Line's trench gear).

**Audio ids** (ui-audio):
- music:
  - `orchard` (melancholy, harmonica and plucked strings)
  - `trenches` (tense, slow, a distant drum)
  - `fire_control_boss` (mechanical, a march gone wrong)
  - `widow` (sparse, fast, a ticking pulse)
  - `ceasefire` (a warm, short version of the orchard theme)
- sfx: `mine_blast`, `shell_whistle`, `apple` (a crunch), `radio` (a field-radio
  click and hiss), `crow`, `whistle` (a ceasefire whistle)

**UI** (ui-audio):
- a **Log** tab in the pause menu (the Courier's Log), built from
  `data/deliveries.json` and Game.flags: open deliveries first, then delivered ones
  with a stamp
- a mine-blast red flash on the HUD
- the battle "dug in" badge and the "retreat" message, if battle asks for them

**Ownership** is as in the table at the top: mines and shelling are world's;
deliveries.json is story's; the Log tab is ui-audio's; dug in, retreat and Fire
Control are battle's.

### Chapter 4 engine details, as built (world)

The authoritative key list is still the header of `scripts/world/area.gd`; mines
and shelling live in `scripts/world/hazards.gd`.
- **Mines:** `"mines": [{"id", "pos", "if_flag", "unless_flag"}]`. Only the ability
  button's Scan marks them (no walk-by auto-reveal, so the minefield is a choice);
  a marked mine stays marked across visits (flag `mine_seen.<area>.<id>`) and is a
  0.5 m blocker. The leader within 0.55 of an unmarked one sets it off and spends
  it (`mine.<area>.<id>`). Followers and riders never trigger mines; whoever leads
  does. `"mine_hint"` (event id or inline commands) runs after the first mine
  that ever goes off in the area (flag `mine_hint.<area>`).
- **Shelling:** `"shelling": [{"x", "z", "period" (7.0, at least 2.0), "first"
  (seconds before the first shell, default half a period), "until_flag",
  "if_flag", "unless_flag"}]`. The clock only runs while the leader is inside
  and the party is free; the shadow grows over 1.6 s with a red target ring of
  radius 1.4. A shell landing during an event, or after `until_flag` is set,
  is harmless. Optional `"shell_hint"`, like `mine_hint` (flag `shell_hint.<area>`).
- **A blast** (both): sfx `mine_blast`, shake, fireball, shockwave, paper scraps,
  dirt, smoke, a scorch, then every party robot loses ceil(10% of max Integrity)
  through `rules.gd` (never below 1; a robot already at 0 stays at 0). The
  leader is thrown back along their own trail to the newest point that is clear
  of the blast (1.2 m for mines, 2.0 m for shells), inside the bounds, out of
  blockers, out of deep water unless the leader wades, and 1.2 m from every
  hidden mine. If no point qualifies the leader stays put. No battle starts.
- **HUD hook (for ui-audio):** `hud.blast_flash(strength)` is called on every
  blast and emits the HUD signal `blast_flashed(strength: float)`. If
  `res://scenes/ui/blast_flash.tscn` exists, the HUD adds it once and calls its
  `play(strength: float)` instead of drawing its own red flash, so ui-audio can
  own the look without touching world files. The area also emits
  `blasted(at: Vector3, kind: String)` ("mine" or "shell") and is in the group
  `"area"` (`get_tree().get_first_node_in_group("area")`).
- **Craters:** a piece with `"art": "crater"` draws a scorch until the art exists.
- **Backdrops:** `orchard` (low gold sun, long shadows, drawn hills and apple-tree
  rows, grass tufts, pollen motes, sun glow, a faint Halo; it also tiles an
  optional `orchard_far` layer), `trenches` (overcast, smoke columns, dead trees,
  far gun flashes and thuds until `fire_control_beaten`), `bunker` (interior,
  `ceiling_y` 4.0, `bunker_back_wall` art or drawn concrete with a hazard band,
  green CRT screens, red alert lamps). Missing `ground_orchard_tile` and
  `ground_mud_tile` fall back to drawn earth, not floor tiles.
- Dev rooms: `dev_orchard` (mines, hint), `dev_trench` (shelling), `dev_bunker`.
