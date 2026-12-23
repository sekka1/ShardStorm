# Shardstorm

A neon arena shooter for 1 to 4 players on one screen. Fly, aim and blast your way
through 15 levels of geometric enemies and three bosses, then keep going in Overdrive.

![Four players on level 3](docs/images/02_level3_four_players.png)

## Two looks, same game

Pick a theme on the title screen (it's remembered next time):

- **Neon Geometry:** glowing ships blasting geometric enemies in a dark arena.
- **Storybook Critters:** four animal heroes (Bramble the bunny, Miso the cat, Pudding the
  duckling and Moss the frog) walk around a meadow and throw seeds, feathers, berries, bees
  and bouncy balls at mischievous critters, from Mushlings and Prickle hedgehogs to the
  Old Stump, Mother Webweaver and the Night Owl. Shields become soap bubbles, and every
  sound changes too: soft tosses, squeaky pops, bubble bursts, chimes, boings and a
  music-box tune.

The levels, enemies' behaviour, weapons, shields and respawn rules are identical in both.

![Storybook Critters on level 3](docs/images/12_critters_level3_four_players.png)

## Download and play

Get the latest zip from the [Releases page](https://github.com/sekka1/ShardStorm/releases).

**Windows:** unzip `Shardstorm-Windows.zip`, pair or plug in your Xbox controllers, and
double-click `Shardstorm.exe`. If Windows shows "Windows protected your PC", click
**More info**, then **Run anyway** (the game isn't code-signed).

**macOS:** unzip `Shardstorm-macOS.zip` and move `Shardstorm.app` to Applications. The
app isn't notarized, so the first time, right-click it and choose **Open**, then **Open**
again. (On newer macOS: try to open it once, then go to System Settings > Privacy &
Security and click **Open Anyway**.)

On the title screen, each player presses **A** on a controller or **Enter** on the
keyboard to join, then **Start** or **Enter** begins the game. Up and down choose the
start-level or theme row, and left and right change it. You can start at any level you
have already reached.

## Controls

| | Controller | Keyboard + mouse |
|---|---|---|
| Move | Left stick (or d-pad) | W A S D |
| Aim and fire | Right stick (RT or A also fires) | Mouse + left click, or the arrow keys |
| Nova bomb | LB, RB or LT | Space or right click |
| Pause | Start | Esc |
| Join mid-game | Start | Enter |

F11 toggles fullscreen and M turns the music on or off. Up to 4 players: any mix of
controllers plus one keyboard-and-mouse player.

## How it plays

- **Shields:** every ship has a 4-segment shield. Each hit wears one segment away; once
  it's gone, the next hit destroys the ship.
- **Pickups** drop from enemies: **+** repairs 2 shield segments, **S** repairs all of
  them, **P** raises your gun (5 levels), **B** adds a nova bomb, **1UP** adds a life.
- **Special weapons** last 16 seconds: **L** Lance (piercing beams), **S** Scatter
  (shotgun), **H** Seeker (homing missiles), **R** Ricochet (bouncing shots).
- **Enemies:** 11 kinds, including Darters that dash, Weavers that dodge your shots,
  Splitters that burst into shards, Tethers joined by a spinning beam, Sowers that lay
  mines and Wraiths that fade out and lunge.
- **Bosses:** The Lattice (level 5), The Brood Mother (level 10) and The Overmind
  (level 15). Clear level 15 to unlock Overdrive, where the levels repeat with tougher
  enemies.
- **Lives and respawning:** each player has 3 lives. A player who runs out sits out until
  the next level. If the whole team goes down, choose **Respawn at this level** (3 lives
  and full shields, score back to where it was when the level began) or
  **Restart from level 1**.

## Screenshots

| | |
|---|---|
| ![Title screen](docs/images/01_title_lobby.png) | ![Level 7](docs/images/03_level7_minefield.png) |
| ![The Lattice](docs/images/04_boss_lattice.png) | ![The Brood Mother](docs/images/05_boss_brood_mother.png) |
| ![The Overmind](docs/images/06_boss_overmind.png) | ![Respawn choice](docs/images/07_game_over_respawn_choice.png) |
| ![Critters title screen](docs/images/11_critters_title_lobby.png) | ![Critters level 7](docs/images/13_critters_level7_minefield.png) |
| ![The Old Stump](docs/images/14_critters_boss_lattice.png) | ![Mother Webweaver](docs/images/15_critters_boss_brood_mother.png) |
| ![The Night Owl](docs/images/16_critters_boss_overmind.png) | ![Critters respawn choice](docs/images/17_critters_game_over_respawn_choice.png) |

## Development

See [DEVELOPMENT.md](DEVELOPMENT.md) for running from source, tests, builds and releases.

Made with [LÖVE 11.5](https://love2d.org).
