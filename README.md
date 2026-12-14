# minios-packages

Package repository for [MiniOS](https://github.com/zip132sy/OC-Emulator) (the 4 KB EEPROM OS).

## Layout

- `index.lua` - package metadata: `return { name = { ver, desc, file, deps } }`
- `pkgs/<name>.lua` - package payload; loaded into MiniOS like a toolkit and
  registers commands in `D` (or globals such as `UI`)

## Packages

| name | version | deps | description |
|---|---|---|---|
| `hello` | 1.0 | - | print a greeting (`hello [name]`) |
| `ui` | 1.0 | - | small screen helpers, global `UI` table |
| `fortune` | 1.0 | - | print a random saying |
| `clock` | 1.0 | - | live clock until a key is pressed |
| `todo` | 1.0 | `ui` | simple todo list in `/todo.txt` |
| `snake` | 1.0 | `ui` | small snake game (arrow keys, q quits) |

## Usage (MiniOS shell)

```
pkg                 list packages (* = installed)
pkg info <name>     details and dependencies
pkg install <name>  install the package and resolve missing dependencies
pkg remove <name>
pkg installed
pkg update          refresh the cached index
```

Packages are installed into `/packages` and load automatically at boot.

Example: `pkg install todo` installs `ui` automatically first, then `todo`.
