# Character sprites

One Blender Python script per character (some scripts build two related
characters). `rig.py` holds the shared helpers: pivots, primitives, surface detail
(rivets, seams, rust, stencils, hazard stripes), animation easing, and the strip
renderer that writes `art/characters/<name>.png`, `<name>_portrait.png`, and
`art/characters/manifest.json` (merged from `manifest_parts/`).

```sh
./render.sh stamp howie        # full size into art/characters/
./render.sh --quick stamp      # 128 px previews into builds/charquick/
./render.sh                    # everything
```

Strip layout: every animation of a character in one horizontal strip; the manifest's
`anims` maps a name to `[first, last]` frame. All frames share one framing, so
nothing jitters when switching animations. Extra manifest keys:

- `frame_size`: `[w, h]` of one frame in pixels.
- `ground_px`: pixels from the bottom of a frame up to the ground line under the
  character's origin (the paper margin sits below it). Offset the card down by
  `ground_px / frame_h * height` metres to plant the feet exactly.

Stationary characters (sentry_turret, signal, sprinkler_sentinel, security_kiosk,
scarecrow_sentry, gun_battery) and the bosses that never leave their arenas
(valued_customer_boss, fire_control_boss) have no walk cycle; their `walk` points at `idle`. NPCs have `talk` instead of battle anims.
Pick also has `dig` (its field ability; `anim_fps.dig` is 10).

Scripts that build two characters: `prim.py` (prim, prim_boss), `mowers.py`
(lawnbot_npc, lawn_bot), `reclaimer.py` (reclaimer, reclaimer_mk2: `-- --mk1` or
`-- --mk2` for one), `valued_customer.py` (valued_customer, valued_customer_boss:
`-- --npc` or `-- --boss`), `line_soldier.py` (line_soldier for the Line in olive,
line_soldier_other for the Other Line in slate blue: `-- --line` or `-- --other`).
`fire_control.py` builds `fire_control_boss`.

Chapter 4 paint: the Line is olive with a cream disc mark, the Other Line slate blue
with brick trim and a cream diamond. No-man's-land enemies are dun, mud and rust;
Fire Control and its gun battery are bunker concrete and grey-green steel. Widow is
black lacquer and blued steel with red only on the eye-slit, seam and hourglass. The Mk2 shares every line of the Reclaimer's upper body,
so a change to the original carries over.
Art faces right; mirror in-engine (and the stencilled text mirrors with it).
