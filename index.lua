-- MiniOS package index (loaded by /toolkits/pkg.lua)
-- name = { ver, desc, file, deps = { package names } }
return {
  hello = {
    ver = "1.0",
    desc = "print a greeting",
    file = "pkgs/hello.lua",
    deps = {},
  },
  ui = {
    ver = "1.0",
    desc = "small screen helpers for apps (UI table)",
    file = "pkgs/ui.lua",
    deps = {},
  },
  fortune = {
    ver = "1.0",
    desc = "print a random saying",
    file = "pkgs/fortune.lua",
    deps = {},
  },
  clock = {
    ver = "1.0",
    desc = "live clock until a key is pressed",
    file = "pkgs/clock.lua",
    deps = {},
  },
  todo = {
    ver = "1.0",
    desc = "simple todo list in /todo.txt",
    file = "pkgs/todo.lua",
    deps = { "ui" },
  },
  snake = {
    ver = "1.0",
    desc = "small snake game (arrow keys, q quits)",
    file = "pkgs/snake.lua",
    deps = { "ui" },
  },
}
