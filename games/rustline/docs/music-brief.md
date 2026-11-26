# Rustline: music brief

For the owner, making the music in Suno ([stack/04](../../../stack/04-art-and-audio.md)).
Two tracks: a theme for the title and a loop for the battles. Victory and defeat
stingers can come later; for now the game's own synthesised stingers cover them.

## What the game needs

### 1. Title theme (`theme`)
- **Feel:** gritty, mechanical and determined. The war is over, the armies have gone,
  and a ragtag company of salvaged machines is about to take back the frontier. Dusty
  and a little lonely, with resolve underneath: a quiet promise, not a battle cry.
- **Sound, by feel:** rusted, worn-in machinery made musical: a heavy, slow beat like a
  big machine at work, low driving bass, a twangy or slightly distorted guitar over a dry,
  open frontier landscape, maybe a lonely lead line (a harmonica-like tone, a whistled
  synth, or a bowed string). Electronic textures welcome if they sound worn, not shiny.
- **Tempo:** about 80–92 BPM.
- **Length:** 1:30–2:30. It loops under the title (people sit there briefly), so end on
  something that flows back into the start, not a fade.
- **No vocals.**

### 2. Battle loop (`battle`)
- **Feel:** focused and tactical, with steady pressure. You're thinking, not panicking:
  the game is turn-based, and a player may spend a minute on one move. Determined and
  gritty, the same world as the theme, but in motion.
- **Rhythm:** a steady, mechanical pulse, like pistons or a marching machine. Never stops.
- **Tempo:** about 96–110 BPM.
- **Length:** 2:30–4:00. It loops for the whole battle (20–40 minutes), so it must still
  be pleasant on the tenth time through.
- **Energy:** level from start to finish, with no big build-ups, drops, breakdowns or
  sudden silences: the battle's drama comes from the turns, and a swell in the music
  would feel like something happening on the board.
- **Leave room for the effects.** The game has cannon thumps, metal clangs, explosions,
  artillery whistles, servo whirs, a bright capture chime and turn horns. The music
  shouldn't have horns, sirens, whistles, explosions or chimes of its own, or they'll be
  mistaken for the game. Keep the low end from being too booming (the cannon and the
  explosions live there) and the melody in the middle range.
- **Loops seamlessly.** A clean ending that runs straight back into the beginning.
- **No vocals.**

### Later, maybe: victory and defeat stingers
3–6 seconds each, in the theme's sound: victory a short, proud, hard-won rise; defeat
a slow, heavy fall that sounds like a machine powering down. Not needed for 0.2: the
game's synthesised `win` and `lose` stingers stand in.

## Suno settings
- **Instrumental:** on.
- **Title:** your choice.
- **Style, theme:**

  > Instrumental, gritty frontier rock with mechanical industrial textures, dusty and
  > determined. Slow heavy beat like a big machine at work, low driving bass, twangy
  > reverb guitar, a lonely lead melody, worn analogue synth pads. Lonely but resolved,
  > 86 BPM, minor key, no vocals, clean ending that loops.

- **Style, battle loop:**

  > Instrumental, tense tactical industrial rock, focused and determined. Steady
  > mechanical pulse like pistons, palm-muted distorted guitar, low driving bass,
  > clanking metallic percussion, gritty analogue synth. Steady energy throughout, no
  > build-ups or drops, 104 BPM, minor key, no vocals, clean ending that loops.

- **Exclude styles** (if your Suno version has the field): vocals, choir, sirens,
  horns, explosions, orchestral swell, EDM drop, epic trailer.

Don't put an artist, composer or another game's or film's name in the prompt. Describe
the feel only (stack/04).

## How to pick a take
Play it under the game: Rustline is installed in Arcade.
1. Is the battle loop still pleasant on the fifth loop, while you think about a move?
   This matters most.
2. Does anything in it sound like a horn, a whistle, a chime or an explosion?
3. Is the energy level, or does it surge somewhere?
4. Does it end cleanly enough to loop?

## Handing it over
Download the **MP3** (or the WAV, if the loop has to be perfectly seamless and the MP3
gap is audible) and put it anywhere I can reach (for example `C:\dev\game-studio\
games\rustline\audio\music\`), then tell me its name and the Suno version if you know it.
I'll do the rest:
- set the loop and trim the ending;
- match its loudness to Iron East's theme;
- add it to `audio/manifest.json` (as `theme` or `battle`) and play it on the Music bus;
- add it to `docs/credits.md`.
