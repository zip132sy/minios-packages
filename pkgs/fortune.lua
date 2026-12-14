-- fortune 1.0 - print a random saying (adds: fortune)
local Q = {
  "Simplicity is prerequisite for reliability.",
  "Premature optimization is the root of all evil.",
  "Programs must be written for people to read.",
  "First, solve the problem. Then, write the code.",
  "Talk is cheap. Show me the code.",
  "Make it work, make it right, make it fast.",
  "Simplicity is the soul of efficiency.",
  "Deleted code is debugged code.",
}

D.fortune = function()
  W(Q[math.random(#Q)] .. "\n")
end
