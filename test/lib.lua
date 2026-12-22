dofile("harness.lua")
function step(name, fn, wait)
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then print("FAIL " .. name .. "\n" .. tostring(err)) end
  frames(wait or 40)
end
-- number of the running fight of this kind
function fightId(kind) return Battlefield:Instance():GetBattlefiledID(kind) end
function login(prep)
  if prep then prep(package.loaded["Offline/Server"].Data()) end
  step("server list", function() HandlerLogin.RequestGetServerList() end)
  step("login", function() HandlerLogin.RequestLoginAccount("x", "123456") end)
  step("scene loaded", function() SCENE_CALLBACK() end)
  HandlerMessage:Set_InGame(true)
end
-- opens a window and complains when the mod keeps it shut
function open(name, data)
  step("open " .. name, function() UIWindManage.ShowWind(name, data or {}) frames(20) end)
  if OfflineBlockedWindows[name] then print("FAIL " .. name .. " is blocked by the mod") end
end
function report(tag)
  local f = io.open("data/offline_log.txt"); local s = f:read("*a"); f:close()
  print("---- log " .. (tag or ""))
  for line in s:gmatch("[^\n]+") do
    if not line:find("not implemented") then print(line:sub(1, 300)) end
  end
end
