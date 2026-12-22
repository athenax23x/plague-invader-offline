dofile("harness.lua")
function step(name, fn)
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then print("FAIL " .. name .. "\n" .. tostring(err)) end
  frames(40)
end
function login(prep)
  if prep then prep(package.loaded["Offline/Server"].Data()) end
  step("server list", function() HandlerLogin.RequestGetServerList() end)
  step("login", function() HandlerLogin.RequestLoginAccount("x", "123456") end)
  step("scene loaded", function() SCENE_CALLBACK() end)
end
function report(tag)
  local f = io.open("data/offline_log.txt"); local s = f:read("*a"); f:close()
  print("---- log " .. (tag or ""))
  for line in s:gmatch("[^\n]+") do
    if not line:find("not implemented") then print(line:sub(1, 300)) end
  end
end
