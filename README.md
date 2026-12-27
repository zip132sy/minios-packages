# minios-packages

Package repository for [MiniOS](https://github.com/zip132sy/OC-Emulator) (the 4 KB EEPROM OS).

## Layout

- `index.lua` - package metadata: `return { name = { ver, desc, file, deps } }`
- `pkgs/<name>.lua` - package payload; loaded into MiniOS like a toolkit and
  registers commands in `D` (or globals such as `UI`)
- `docs/API.md` - MiniOS API and package development guide

## Packages

| name | version | deps | description |
|---|---|---|---|
| `ui` | 1.4 | - | small screen helpers, global `UI` table; seamless incremental `UI.screen()` row renderer and buffered `UI.canvas()` cell renderer (accepts 24-bit RGB and palette indices 0..15, or 0..255 with `isPalette=true`; default 16-color + 256-color palette); color depth detection (`UI.mono()`, `UI.highColor()`, `UI.colorDepth()`, `UI.maxColorDepth()`) for low-depth/monochrome screens |
| `devkit` | 1.2 | `ui` | MiniOS app development tool (package app like `ui`, adds global `DEV` + full-screen `dev` workbench + built-in editor): `dev new <name> [command|ui]`, `dev import <name>` (installed/repo package → editable project), `dev bump <name> [patch|minor|major|x.y.z]`, editor Tab completion (keywords, MiniOS API, document words; repeat Tab cycles; no match inserts two spaces), sandbox test runner (`tests.lua` with `T.test/T.eq/T.ok/T.contains/T.key/T.input`), static lint (syntax, forbidden OC APIs, LuaJ goto/local-limit, i18n, cleanup, custom UA), contextual coding hints + F8 snippet picker, packaging (`/dev/dist/<name>/`: payload, index entry, README row, manifest), and review publishing (`dev publish` → `https://m.zip132sy.asia/devkit`, review required; approved packages served as a MiniOS `pkg` source at `https://m.zip132sy.asia/devkit/repo`); all ESC actions also work with F9/F10/q on real OpenComputers where Esc closes the screen |
| `hello` | 1.1 | - | print a greeting (`hello [name]`) |
| `fortune` | 1.1 | - | print a random saying |
| `clock` | 1.2 | - | live clock until a key is pressed; seamless refresh |
| `calendar` | 1.4 | `ui` | month calendar, `calendar [month year]`; arrows change month/year, `t` today; seamless refresh |
| `calculator` | 1.5 | `ui` | UI calculator: `calculator` opens a full-screen keypad (arrows move, enter/space press) with direct expression typing, history and `ans`; `calculator <expr>` evaluates one expression; supports `ans`, `pi`, `e`, `sqrt`, `sin`, `cos`, `log`, ...; falls back to black/white + inverse highlight on low-depth/monochrome screens |
| `diskfree` | 1.1 | - | view disk capacity, used and remaining space for every filesystem; aliases `df`, `dfree`; supports English/Chinese |
| `weather` | 1.1 | - | current weather from wttr.in: `weather [city]` (approx. location when omitted) |
| `timer` | 1.2 | `ui` | countdown timer: `timer <seconds|mm:ss|hh:mm:ss>`, `s`/space pause, `r` reset, `q` quit; seamless refresh |
| `fm` | 1.6 | `ui` | file manager: arrows move, enter open/view, `x` run selected `.lua` file in two modes (1 as Lua script, 2 as MiniOS application command), file size display in list/header/viewer, backspace parent, `r` reload; seamless refresh |
| `todo` | 1.1 | `ui` | simple todo list in `/todo.txt` |
| `notepad` | 1.8 | `ui` | full-screen notepad, `notepad [file|example]` (default `/notes.txt`), built-in complete example (also F9 menu `e example`), F9 menu: save/open/new/example/quit; seamless canvas refresh; F9 menu hint stays visible next to status messages; UTF-8/Chinese input with display-width cursor |
| `paint` | 1.6 | `ui` | drawing app, `paint [file]` (default `/paint.bmp`); arrows move, space paint, `1`-`8` colors, `0`/`e` eraser, `c` clear, `s` save, `l` load; saves a real 8-bit palette BMP image (legacy text drawings still load); on low-depth/monochrome screens cells show their color number and the cursor uses inverse video |
| `stopwatch` | 1.4 | `ui` | stopwatch (`s` start/stop, `r` reset, `q` quit); seamless refresh |
| `guess` | 1.1 | - | guess a number from 1 to 100 |
| `sysmon` | 1.5 | `ui` | system dashboard: memory, disks, energy and component list; seamless refresh |
| `reactor` | 1.5 | `ui` | reactor monitor/control (Big Reactors `br_reactor`, etc.): `t` toggle active, `r` refresh; seamless refresh |
| `turbine` | 1.5 | `ui` | turbine monitor/control (Big Reactors `br_turbine`, etc.): `t` toggle active, `r` refresh; seamless refresh |
| `robot` | 2.13 | `ui` | robot center: menu with `1. Install EFI` (flash 4084-byte MR1 v4 firmware for drone/robot EEPROM, sets label `RobotEFI`; v4 puts the target modem address in each command so nearby robots/drones ignore traffic meant for others — reinstall EFI on all devices, old v3 firmware still works alone with a warning) and `2. Control devices` (scan local + remote robots/drones with repeated discovery pings; the list shows every known device including offline ones with firmware tag); device list and control screens show online/offline status and time since last check; menu, device list and control pages render incrementally via gpu (only changed rows, ignoring emulator heartbeat ticks) so they do not flicker; realtime energy, coordinates, light color and drone speed; remote page shows the firmware version from discovery and warns when a device reports no state (old EFI); `c` command console (`fwd/back/up/down`, turn, `goto x y z`, `pos`, `energy`, `speed`, `wp list`, `wp add`, `wp goto`, `run <script.lua>`, `light`, `detect`, `compare`, `inv`, `recipes`, `craft <recipe> [n]` and more); Lua script runner with robot API (`forward`, `goTo`, `pos`, `energy`, `speed`, `waypoints`, `addWaypoint`, `craft`, `detect`, `compare`, `inventory`...); `n` waypoint browser with `a` to mark a waypoint at the current position and go to waypoint; waypoints are scanned through the navigation upgrade, the Mods navigation namespace or the robot proxy; Mods crafting recipes (planks, sticks, crafting table, chest, furnace, torch, stone/iron/diamond tools); inventory view (`i`) uses Mods `inventoryText`/`getInventory`, and on real OpenComputers falls back to robot/drone `inventorySize` + `inventory_controller.getStackInInternalSlot` (install the inventory_controller upgrade for item names, and reinstall EFI for remote devices); on real OpenComputers with the Crafting Upgrade, `craft` / `m` calls `component.crafting.craft(count)` on the robot's top-left 3x3 inventory grid (reinstall EFI for remote devices), and `recipes` shows the 3x3 crafting guide instead of n/a |
| `drone` | 1.6 | `ui` | OC drone control: arrows/WASD move, `u`/`j` up/down, `+`/`-` acceleration, same action keys as robot; energy via `computer.energy()`/`maxEnergy()` |
| `3d` | 1.5 | `ui` | rotating 3D model viewer (`3d` or `cube`): models cube, cone, pyramid, sphere, cylinder, torus with `1`-`6`/`m`; `+`/`-` size; arrows rotate; space pause; `r` reset; realtime FPS counter in the top-right corner |
| `g3d` | 1.2 | `ui` | reusable software 3D library (global `G3D`) + playable demo command `g3d`: optimized DOOM-style raycaster (cached pre-shaded textures/backgrounds, `columnStep`/`setQuality` fast pixel-block mode, responsive held-key input + on-demand redraw, textured walls, ceiling/floor gradients, z-buffered billboard sprites, sliding collision, camera FOV/look up-down, `castRay`/`lineOfSight` queries, runtime `setTile`, minimap with sprite markers), true-3D camera projection (`toView`/`projectView`), line/polygon rasterizer, near-plane clipping, mesh primitives (`meshCube`/`meshPyramid`/`meshPlane`) with filled/outline/wireframe and optional backface culling, built-in textures/sprites, monochrome fallback; `g3d`, `g3d model`, `g3d help` |
| `life` | 1.3 | `ui` | Conway's Game of Life: space pause, `n` step, `r` random, `c` clear, `q` quit; seamless refresh |
| `snake` | 1.3 | `ui` | snake game (arrow keys, `q` quits); seamless refresh |
| `2048` | 1.5 | `ui` | 2048 number puzzle (arrows/WASD, `r` restart, `q` quit); seamless refresh; white-on-black numbers on low-depth/monochrome screens |
| `tetris` | 1.5 | `ui` | falling blocks puzzle (arrows, space drop, `p` pause, `q` quit); seamless refresh; character blocks (`##`/`[]`/`.`) on low-depth/monochrome screens |
| `mines` | 1.6 | `ui` | minesweeper, `mines [easy|medium|hard]` (no argument opens a difficulty menu; `m` switches difficulty in-game; arrows, enter open, `f` flag; only changed cells are redrawn, so hard mode has no full-screen flicker); white-on-black symbols with inverse cursor on low-depth/monochrome screens |
| `ttt` | 1.3 | `ui` | tic-tac-toe against the computer (1-9 move, `r` restart, `q` quit); seamless refresh |
| `chat` | 1.21 | `ui` | MiniOS social app backed by Cloudflare Worker (`https://m.zip132sy.asia/chat/` web UI, API base `https://m.zip132sy.asia/chat`): register/login with unique account name + password, UID as fallback login, User/Admin/Owner role nameplates (default User), admin console, Markdown posts/comments/messages, public/friends/selected-friends posts, comments/likes, friends and blacklist (shown only when logged in), friend quick-message button, blacklist public-feed setting, IP registration limit (default 2), admin server status, groups, private messages; guests can browse public posts but cannot interact; `chat` interactive or `chat help` for CLI commands; inverse spinner/input bar on low-depth/monochrome screens |
| `inv` | 1.4 | `ui` | `inventory_controller` browser/transfer for chests and modded inventories; left/right side, up/down slot, `g` pull stack, `p` put 1; seamless refresh |
| `mcu` | 1.4 | `ui` | OpenComputers microcontroller/Mods device monitor: state, last error, `0`-`5` toggle side, `s` start/stop; seamless refresh |
| `tank` | 1.4 | `ui` | `tank_controller` fluid tank monitor: capacity, level, percentage bar and fluid name; seamless refresh |
| `tankwar` | 1.16 | `ui` | pixel tank battle game (minified source to reduce package size): main menu selects one of 6 game modes, then a per-mode difficulty screen (`1` Easy/简单, `2` Normal/普通, `3` Hard/困难) sets lives, enemy totals, AI speed/fire rate, concurrent enemies, HQ wall strength, spawn tempo — (`1` Campaign/战役 — 3 levels destroy all enemies and protect HQ; `2` Base War/攻防战 — two bases, destroy enemy base `EH` while protecting your HQ, enemies mix base assault and player hunting; `3` Blitz War/闪击战 — single base with random role each round: defender has 5 tanks, attacker has 3; attacker must destroy the base, defender must hold HQ and destroy 3 attackers; win to continue, lose to end, same role is capped at 3 consecutive rounds and silently forced to switch; no time limit; `4` Growth/养成 — eat pickups to grow movement speed, fire rate, max bullets, firepower (up to Lv4) and extra lives, pickups last longer and can stack; `5` Endless/无尽 — endless waves for high score; `6` Link Duel/联机对战 — up to 4 players (at least 2 to start), BOTH Online and Offline offer Create room (host) and Join room (4-digit code) with a lobby list; Online connects to the deployed server `https://m.zip132sy.asia/tankwar` using non-blocking request polling and local prediction for smooth rendering on both OC-Emulator and real OpenComputers (real OC uses internet.request handles with non-blocking finishConnect/read polling; requires internet card; server URL editable in Settings `o`; opening `https://m.zip132sy.asia/tankwar` in a browser gives an online battle / spectate terminal), Offline uses modem/network/link card or direct cable between computers; single-player modes support `i` to pause and view current tank status (not in multiplayer); respawn picks a safe reachable spot or the base spawn point and grants a 3s shield; online play uses held-key auto repeat, fixed-rate move/fire cadence and RTT-based remote position extrapolation with 3 pipelined requests for parity with the low-latency web client; `l` in the main menu logs in with a website account (registration only on the website), `t` opens tournament/ranking with random 1v1 matchmaking (start 20 points, win promote +3 / lose -2, server-side anti-cheat behavior checks and admin console); 4-slot arena deathmatch with 5 HP and 3 lives each; destroyed tanks respawn at their spawn point with a 3s shield, last tank standing wins); persistent best score, settings menu (`o` in main menu: friendly fire on own HQ OFF by default, editable online server URL, saved to `/tankwar.cfg` with last mode/difficulty), 4 AI tank types (`s` scout, `h` hunter, `n` sniper, `H` heavy), 6 power-ups (`()` shield, `++` life, `!!` bomb, `ZZ` freeze, `WW` repair HQ walls, `^^` firepower), water terrain, explosions and spawn shield; `arrows`/`WASD` move, `space`/`j` fire, `p` pause, `r` restart, `m` back to menu when paused/game over, `q` quit; seamless canvas refresh and low-depth/monochrome fallback (`##` brick, `[]` steel, `~~` water, `@` player, `*` shot, `HQ` base, `EH` enemy base) |
| `gomoku` | 1.3 | `ui` | five in a row against the computer: arrows/WASD move, enter place, `u` undo, `r` restart, `q` quit; seamless refresh; white `X`/`O` symbols with inverse cursor on low-depth/monochrome screens |
| `hex` | 1.2 | `ui` | hex file viewer: `hex <file> [offset]`; up/down scroll, PgUp/PgDn page, `g` goto offset, `q` quit; seamless refresh |
| `piano` | 1.3 | `ui` | on-screen piano: `a s d f g h j k` white keys, `w e t y u` black keys, `[`/`]` octave, `q` quit; seamless refresh; white keys with inverse pressed key on low-depth/monochrome screens |
| `plot` | 1.2 | `ui` | terminal function plotter: `plot sin(x)` / `plot x^2-2`; `+`/`-` zoom, arrows pan, `a` autofit, `i` input, `r` reset; seamless refresh |
| `ppt` | 1.9 | `ui` | practical slide deck editor and presenter: `ppt [file|example]`; TAB completion popup for `@layout`/`@theme` directives, themes, layouts and deck vocabulary (repeat Tab cycles candidates, no match inserts two-space indent); built-in complete example (menu `E` or `ppt example`); command menu (`Esc`/`F9`/`F10`, Backspace close, quit/save confirm prompt visible) with selectable actions + shortcut letters, `F1` help & usage guide, `# title`, `## subtitle`, nested `-` bullets, `1.` numbered, `>` quotes, fenced code blocks, `//` speaker notes, `@layout: title|content|section`, 5 themes (`midnight/ocean/amber/forest/paper`), `---` separates slides; framed slides with progress bar, footer, elapsed timer and content scrolling; slide move up/down/duplicate/delete; `F5` present current, `F6` new slide, `F7` duplicate, `F8` overview, `[` `]` prev/next slide; presenter: left/right page, up/down scroll, Tab overview, T theme, N notes, B black screen, H/F1 help, E edit, Q back; UTF-8/Chinese input; monochrome/low-color fallback |
| `word` | 1.7 | `ui` | word processor: `word [file|example]`; built-in complete example (F9 menu `e example`); markup `#` heading, `##` subheading, `-` bullet, `>` quote, `**bold**`, `*italic*`, `` `code` ``; F5 or F9 menu `p` shows wrapped formatted preview; F9 menu save/save as/open/new/find; UTF-8/Chinese input with display-width cursor; black/white preview on low-depth/monochrome screens; F9 menu hint stays visible next to status messages |
| `sheet` | 1.7 | `ui` | spreadsheet: `sheet [file|example]` (CSV); built-in complete example (F9 menu `e example`); arrows move, enter edits a cell, Del clears, F9 menu save/open/new; formulas start with `=`, support `A1` refs, ranges `A1:B3` and `SUM/AVG/MIN/MAX/COUNT/PRODUCT/ABS/ROUND/SQRT`; UTF-8/Chinese cell text; inverse header/selection on low-depth/monochrome screens; F9 menu hint stays visible next to status messages |
| `mindmap` | 1.7 | `ui` | outline/mindmap: `mindmap [file|example]`; built-in complete example (F9 menu `e example`); `- root` with 2-space indents per level, F5 or F9 menu `p` shows an indented tree preview (scroll with arrows/PgUp/PgDn); F9 menu save/open/new; UTF-8/Chinese input with display-width cursor; black/white preview with ASCII tree connectors on low-depth/monochrome screens; F9 menu hint stays visible next to status messages |

## Language switching

The `lang.lua` toolkit adds global Chinese/English switching:

- `lang` or `lang toggle` - toggle between English and Chinese
- `lang zh` / `lang en` - select a language explicitly
- `lang status` - show the current language
- Press `F2` in any running program to toggle language immediately

The preference is saved in `/lang.txt` and applied automatically at boot.
All packages and toolkits support both English (`en`, default) and Simplified
Chinese (`zh`); package descriptions in `pkg` also follow the selected language.

## Chinese / UTF-8 input

The shell line editor (`sh.lua`), `nano`, `word`, `ppt`, `sheet`, `mindmap`,
`notepad`, `chat` and all text prompts accept UTF-8 / Chinese input from the
web console or IME (`key_down` Unicode code points), with character-wise
backspace and display-width-aware cursors. Other apps that take text arguments
(`todo`, `weather`, `guess`, robot console prompts, `pkg`, ...) inherit UTF-8
input from the shell line editor.

## Usage (MiniOS shell)

```
pkg                 list packages (* = installed, ^ = update available)
pkg search <word>   search package names and descriptions
pkg info <name>     details, dependencies and installed version
pkg install <name>  install the package and resolve missing dependencies
pkg upgrade [name]  update outdated packages (all when omitted)
pkg outdated        list installed packages with newer versions
pkg remove <name>
pkg installed
pkg update          refresh index and automatically install all updates
```

Packages are installed into `/packages` and load automatically at boot.

## DevKit (application development tool)

`pkg install devkit` installs the developer toolkit (as a normal package app, like `ui`; it also exposes the global `DEV` library table).

```
dev                         # full-screen DevKit workbench
dev new myapp [command|ui]  # create /dev/projects/myapp/{app.lua,tests.lua,meta.lua,README.md}
dev import <name>           # import an installed/repo package as an editable project
dev edit myapp              # built-in editor: Tab completion, F1 hints, F5 save, F6 file, F8 snippet
dev bump myapp [part]       # bump version (patch/minor/major or x.y.z)
dev test myapp              # sandbox runner for tests.lua / test_*.lua (T.* assertions)
dev lint myapp              # static checks: syntax, OC sandbox APIs, LuaJ compat, i18n, cleanup, network UA
dev hint [word] / dev snip <id>  # coding hints & snippets
dev pack myapp              # lint + tests + build /dev/dist/myapp/
dev publish myapp [note]    # submit to the review server (pending review approval)
dev status <id>             # query review result
dev repo                    # reviewed repository address and pkg source command
```

Publishing goes to `https://m.zip132sy.asia/devkit`; a reviewer must approve the submission before it is published. Approved packages are served as a standard MiniOS package source at `https://m.zip132sy.asia/devkit/repo`. Newer MiniOS `pkg` includes this reviewed source built in, so `pkg update` / `pkg install <name>` can find approved packages without adding it manually (on older `pkg`, run `pkg source add https://m.zip132sy.asia/devkit/repo` first).

On real OpenComputers the Esc key may close the screen. All MiniOS package apps therefore provide an alternative key for Esc actions (usually `q`/`x`, Backspace, or `F9`/`F10`); DevKit itself uses `F9`/`F10` to save/return, cancel snippets and cancel prompts.

## G3D (software 3D library)

`pkg install g3d` installs a reusable 3D library for MiniOS apps (global `G3D`, depends on `ui`) and the `g3d` demo command.

```
g3d          # playable DOOM-style raycaster demo (W/S move, arrows turn, A/D strafe, M map, F1 help, Q/F9 quit)
g3d model    # rotating true-3D mesh demo (G3D.project + G3D.drawMesh)
g3d help     # API summary
```

Library highlights (full reference in `docs/API.md`):

- **Raycasting world**: `G3D.newRaycaster(opts)` with map rows, per-tile textures, sprites, FOV, collision radius, lighting (`lightBoost/lightFalloff/minLight/sideShade`) and vertical look (`opts.look` / `engine:setLook(v)`); `engine:render(canvas, W, H, opts)`, `engine:move(fwd, strafe, dt)`, `engine:turn(delta)`, `engine:setPose(x, y, dir)`, `engine:setTile(tx, ty, ch)`, `engine:castRay(...)`, `engine:lineOfSight(...)`, `engine:drawMinimap(canvas, W, H, opts)` (sprite markers included by default)
- **Responsive fast mode**: `columnStep` / `opts.columnStep` (`1` full, `2` fast pixel blocks, `4` ultra-fast) and `engine:setQuality(step)`; wall rays and canvas writes are grouped into repeated-char blocks. The built-in `g3d` demo and `doomtext` automatically use 2-column blocks on real OC/LuaJ and full resolution on desktop previews; their loops redraw on demand (idle frames skipped) and track held keys for smooth movement
- **Textures & sprites**: `G3D.texture(rows, { base=0xRRGGBB, colors={...} })`, `G3D.shadedLevel(tex, level, bgFactor)` cached shading; built-ins `G3D.textures.{brick,stone,metal,tech,wood}` and `G3D.sprites.{torch,barrel,pillar,goblin}`
- **True 3D helpers**: `G3D.camera3d`, `G3D.toView`, `G3D.projectView`, `G3D.project`, `G3D.drawLine`, `G3D.fillPoly`, `G3D.meshCube`, `G3D.meshPyramid`, `G3D.meshPlane`, `G3D.drawMesh` (painter-sorted filled faces + outlines or wireframe, near-plane clipping, optional `opts.cull = true` for meshes with outward-facing faces)
- **Helpers**: `G3D.rgb`, `G3D.shade`, `G3D.mix`; renderer automatically falls back to monochrome chars via `UI.mono()`; v1.1 caches pre-shaded textures/backgrounds for much faster rendering on real OC/LuaJ

Example:

```lua
local engine = G3D.newRaycaster({
  map = { "#####", "#...#", "#...#", "#####" },
  textures = { ["#"] = G3D.textures.brick },
  sprites = { { x = 2.5, y = 2.5, tex = "torch", scale = 0.5, glow = true } },
  x = 1.5, y = 1.5, dir = 0,
})
local g = UI.canvas()
engine:render(g, 80, 23)
g:flush()
```

Example: `pkg install tetris` installs `ui` automatically first, then `tetris`.
Installing a package skips dependencies that are already installed; if an
installed dependency has a newer version, `pkg` asks before updating it.
