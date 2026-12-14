-- MiniOS package index (loaded by /toolkits/pkg.lua)
-- name = { ver, desc, file, deps = { package names } }
return {
  ["2048"] = {
    ver = "1.0",
    desc = "slide and merge number tiles (arrows/WASD)",
    file = "pkgs/2048.lua",
    deps = { "ui" },
  },
  clock = {
    ver = "1.0",
    desc = "live clock until a key is pressed",
    file = "pkgs/clock.lua",
    deps = {},
  },
  fortune = {
    ver = "1.0",
    desc = "print a random saying",
    file = "pkgs/fortune.lua",
    deps = {},
  },
  guess = {
    ver = "1.0",
    desc = "guess a number from 1 to 100",
    file = "pkgs/guess.lua",
    deps = {},
  },
  hello = {
    ver = "1.0",
    desc = "print a greeting",
    file = "pkgs/hello.lua",
    deps = {},
  },
  mines = {
    ver = "1.0",
    desc = "minesweeper game (easy/medium/hard)",
    file = "pkgs/mines.lua",
    deps = { "ui" },
  },
  notepad = {
    ver = "1.0",
    desc = "full-screen notepad with open and save",
    file = "pkgs/notepad.lua",
    deps = { "ui" },
  },
  paint = {
    ver = "1.0",
    desc = "simple drawing app with save and load",
    file = "pkgs/paint.lua",
    deps = { "ui" },
  },
  reactor = {
    ver = "1.0",
    desc = "reactor monitor and control (Big Reactors etc.)",
    file = "pkgs/reactor.lua",
    deps = { "ui" },
  },
  snake = {
    ver = "1.1",
    desc = "small snake game (arrow keys, q quits)",
    file = "pkgs/snake.lua",
    deps = { "ui" },
  },
  stopwatch = {
    ver = "1.0",
    desc = "simple stopwatch (s start/stop, r reset)",
    file = "pkgs/stopwatch.lua",
    deps = { "ui" },
  },
  sysmon = {
    ver = "1.0",
    desc = "system dashboard: memory, disks, energy, devices",
    file = "pkgs/sysmon.lua",
    deps = { "ui" },
  },
  tetris = {
    ver = "1.0",
    desc = "falling blocks puzzle game (arrows, p pause)",
    file = "pkgs/tetris.lua",
    deps = { "ui" },
  },
  todo = {
    ver = "1.0",
    desc = "simple todo list in /todo.txt",
    file = "pkgs/todo.lua",
    deps = { "ui" },
  },
  ttt = {
    ver = "1.0",
    desc = "tic-tac-toe against the computer",
    file = "pkgs/ttt.lua",
    deps = { "ui" },
  },
  turbine = {
    ver = "1.0",
    desc = "turbine monitor and control (Big Reactors etc.)",
    file = "pkgs/turbine.lua",
    deps = { "ui" },
  },
  ui = {
    ver = "1.0",
    desc = "small screen helpers for apps (UI table)",
    file = "pkgs/ui.lua",
    deps = {},
  },
}
