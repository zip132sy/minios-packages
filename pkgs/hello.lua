-- hello 1.0 - print a greeting (adds: hello)
D.hello = function(a)
  if a == "" then
    W("hello from MiniOS\n")
  else
    W("hello " .. a .. "\n")
  end
end
