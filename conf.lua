if os.getenv("LOCAL_LUA_DEBUGGER_VSCODE") == "1" then
  require("lldebugger").start()
end
io.stdout:setvbuf("no")
if arg[#arg] == "-debug" then require("mobdebug").start() end -- debug pas à pas

-- Session de test (testsession.lua) : rien ne change pour une partie normale
local TestSession = require("testsession")
function love.conf(t)
  if TestSession.TEST then
    t.identity = TestSession.IDENTITY -- sauvegardes séparées de celles du joueur
    t.window.title = "GridCrawler - tests"
    t.window.width = TestSession.WINDOW_W
    t.window.height = TestSession.WINDOW_H
    t.window.x = TestSession.WINDOW_POS[1]
    t.window.y = TestSession.WINDOW_POS[2]
    t.modules.joystick = false
  end
end
