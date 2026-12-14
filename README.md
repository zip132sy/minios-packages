# minios-packages

Package repository for [MiniOS](https://github.com/zip132sy/OC-Emulator) (the 4 KB EEPROM OS).

## Layout

- `index.lua` - package metadata: `return { name = { ver, desc, file, deps } }`
- `pkgs/<name>.lua` - package payload; loaded into MiniOS like a toolkit and
  registers commands in `D` (or globals such as `UI`)

## Packages

| name | version | deps | description |
|---|---|---|---|
| `ui` | 1.0 | - | small screen helpers, global `UI` table |
| `hello` | 1.0 | - | print a greeting (`hello [name]`) |
| `fortune` | 1.0 | - | print a random saying |
| `clock` | 1.0 | - | live clock until a key is pressed |
| `todo` | 1.0 | `ui` | simple todo list in `/todo.txt` |
| `notepad` | 1.0 | `ui` | full-screen notepad, `notepad [file]` (default `/notes.txt`), Esc menu: save/open/new/quit |
| `paint` | 1.0 | `ui` | drawing app, `paint [file]` (default `/paint.txt`); arrows move, space paint, `1`-`8` colors, `0`/`e` eraser, `c` clear, `s` save, `l` load |
| `stopwatch` | 1.0 | `ui` | stopwatch (`s` start/stop, `r` reset, `q` quit) |
| `guess` | 1.0 | - | guess a number from 1 to 100 |
| `sysmon` | 1.0 | `ui` | system dashboard: memory, disks, energy and component list |
| `reactor` | 1.0 | `ui` | reactor monitor/control (Big Reactors `br_reactor`, etc.): `t` toggle active, `r` refresh |
| `turbine` | 1.0 | `ui` | turbine monitor/control (Big Reactors `br_turbine`, etc.): `t` toggle active, `r` refresh |
| `snake` | 1.1 | `ui` | snake game (arrow keys, `q` quits) |
| `2048` | 1.0 | `ui` | 2048 number puzzle (arrows/WASD, `r` restart, `q` quit) |
| `tetris` | 1.0 | `ui` | falling blocks puzzle (arrows, space drop, `p` pause, `q` quit) |
| `mines` | 1.0 | `ui` | minesweeper, `mines [easy|medium|hard]` (arrows, enter open, `f` flag) |
| `ttt` | 1.0 | `ui` | tic-tac-toe against the computer (1-9 move, `r` restart, `q` quit) |

## Usage (MiniOS shell)

```
pkg                 list packages (* = installed, ^ = update available)
pkg info <name>     details, dependencies and installed version
pkg install <name>  install the package and resolve missing dependencies
pkg upgrade [name]  update outdated packages (all when omitted)
pkg outdated        list installed packages with newer versions
pkg remove <name>
pkg installed
pkg update          refresh the cached index and check for updates
```

Packages are installed into `/packages` and load automatically at boot.

Example: `pkg install tetris` installs `ui` automatically first, then `tetris`.
Installing a package skips dependencies that are already installed; if an
installed dependency has a newer version, `pkg` asks before updating it.
