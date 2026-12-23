# Developing Shardstorm

Shardstorm is written in Lua for [LÖVE 11.5](https://love2d.org). There are no asset
files: ships, critters, enemies and effects are drawn in code, and all sound effects and the
music loop are generated when the game starts.

## Layout

| Path | What it is |
|---|---|
| `game/conf.lua` | Window settings; turns sound off for `--selftest` and `--shots` |
| `game/main.lua` | Title screen and joining, pause and game-over menus, drop-in, the draw pipeline (scene canvas plus glow) |
| `game/src/game.lua` | One run: spawning, collisions, pickups, nova bombs, level flow, respawn-at-this-level and restart |
| `game/src/player.lua` | Ships: movement, 5 gun levels, 4 special weapons, shields, lives, respawning |
| `game/src/enemies.lua` | The 13 enemy kinds (11 regular, plus Shards and Mines) |
| `game/src/bosses.lua` | The Lattice, The Brood Mother and The Overmind |
| `game/src/levels.lua` | The 15 levels and seeded wave generation; Overdrive loops after level 15 |
| `game/src/input.lua` | Controllers (SDL gamepad mapping), keyboard + mouse, menu navigation |
| `game/src/fx.lua` | Particles, the reactive dot field, screen shake, floating text, glow shader |
| `game/src/audio.lua` | Generated sound effects and music: a synth set for Neon Geometry and a cute set (bells, pops, boings, a music-box loop) for Storybook Critters |
| `game/src/ui.lua` | Title screen, HUD, boss bar, banners, menus |
| `game/src/theme.lua` | The two looks (Neon Geometry, Storybook Critters): critter names, tips, thrown-item speed |
| `game/src/critters.lua` | All Storybook Critters drawing: heroes, enemies, bosses, thrown items, meadow arena |
| `game/src/save.lua` | `progress.txt`: highest level reached and best team score |
| `game/src/bot.lua` | Computer pilots used by the self-test and screenshot scenes |
| `game/src/selftest.lua` | The built-in self-test (`--selftest`) |
| `game/src/shots.lua` | Screenshot scenes (`--shots`) |
| `tests/unit/` | Unit tests (busted, plain Lua; `helper.lua` stands in for LÖVE) |
| `tests/e2e/run.sh` | End-to-end test that runs the real game headless |
| `scripts/build.sh` | Builds `Shardstorm.love` and the Windows zip |
| `scripts/build-macos.sh` | Builds the Mac app zip (run on a Mac) |
| `packaging/windows/README.txt` | The readme that ships inside the Windows zip |
| `docs/images/` | Screenshots used in the README |
| `.github/workflows/tests.yml` | CI: both test suites on every push and pull request |
| `.github/workflows/release.yml` | Release: tests, builds and attaches the Windows and Mac zips to a GitHub release |

## Run the game

Install LÖVE 11.5 (Windows and macOS installers at love2d.org; on Ubuntu,
`sudo apt install love`), then from the repo root:

```sh
love game
```

With no controllers, one player can join with Enter and play with keyboard and mouse.

Command-line options: `--selftest` runs the self-test and exits, `--shots` saves
screenshots and exits, `--mute` starts with sound off.

## Tests

### Unit tests

Pure-Lua tests for the helpers, the level list and wave generation, enemy and boss
definitions and player defaults, using [busted](https://lunarmodules.github.io/busted/).

```sh
# Ubuntu: sudo apt install lua5.1 lua-busted
# elsewhere: luarocks --lua-version 5.1 install busted
busted
```

Settings are in `.busted` (it adds `game/` to the Lua path and loads the LÖVE stand-in).

### End-to-end tests

`love game --selftest` runs the real game code with computer pilots and checks that:

- all 15 levels are cleared with 4 pilots, every regular enemy kind appears, and all
  3 bosses are beaten
- a hit wears one shield segment, a hit with no shield destroys the ship and costs a
  life, and the ship respawns with a full shield
- every pickup and every special weapon works
- losing every life opens the game-over menu, **Respawn at this level** restarts the
  same level with 3 lives and full shields and the score from the level's start, and
  **Restart from level 1** resets the run
- a normal run where ships can die plays for 90 seconds without errors

Even-numbered levels are drawn in the Storybook Critters theme and odd ones in Neon
Geometry, and each critter boss is drawn and named. It prints `PASS` / `FAIL` lines and ends with `SELFTEST: N checks, M failures`; the exit
code is non-zero on any failure. `tests/e2e/run.sh` runs it (under `xvfb-run` when there
is no display), then runs `--shots`, which plays scripted scenes and saves 14 screenshots
(7 per theme) to `tests/e2e/screenshots/`.

```sh
tests/e2e/run.sh
```

## Build

```sh
scripts/build.sh         # build/Shardstorm.love and build/Shardstorm-Windows.zip (Linux or macOS)
scripts/build-macos.sh   # build/Shardstorm-macOS.zip (macOS only)
```

Both scripts download the official LÖVE 11.5 runtime once into `build/cache` and check
it against a pinned SHA-256. The Windows build appends the game to `love.exe`. The Mac
build puts the game inside `love.app`, renames it `Shardstorm.app` and signs it ad hoc
(not notarized).

## Releasing

Push a version tag and the Release workflow does the rest:

```sh
git tag v1.0.0
git push origin v1.0.0
```

It runs both test suites, builds the Windows zip on Ubuntu and the Mac app on a macOS
runner (which also opens the built app and runs its self-test), creates the GitHub
release if it doesn't exist, and attaches `Shardstorm-Windows.zip` and
`Shardstorm-macOS.zip`. Publishing a release on the GitHub website works too. Starting
the workflow by hand from the Actions tab is a dry run: it builds and tests and keeps
the zips as workflow artifacts without releasing anything.

## Saves

The game saves the highest level reached, the best team score and the chosen theme in
`progress.txt`:
`%APPDATA%\shardstorm\` on Windows, `~/Library/Application Support/shardstorm/` on
macOS, `~/.local/share/love/shardstorm/` on Linux.
