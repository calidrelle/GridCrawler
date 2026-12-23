-- Lanceur des tests automatisés, appelé par main.lua en session de test
-- (testsession.lua). Charge tous les fichiers tests/test_*.lua, remet l'état du
-- jeu à zéro avant chaque test (tests/fixture.lua), affiche le résultat de
-- chaque test puis le détail des échecs. Renvoie vrai si tout passe.
local T = require("tests.t")
local Fixture = require("tests.fixture")
local TestSession = require("testsession")

local Runner = {}

function Runner.run()
    local t0 = love.timer.getTime()
    local failures = {}
    local passed = 0

    -- print du jeu ("Map created in...", "** Acte...") coupé pendant les tests
    local gamePrint = print
    local function quiet()
        print = function() end
    end
    local function loud()
        print = gamePrint
    end

    local files = {}
    for _, f in ipairs(love.filesystem.getDirectoryItems("tests")) do
        if f:match("^test_.*%.lua$") then
            table.insert(files, (f:gsub("%.lua$", "")))
        end
    end
    table.sort(files)

    Fixture.init()
    for _, f in ipairs(files) do
        T.currentFile = f
        local ok, err = pcall(require, "tests." .. f)
        if not ok then
            table.insert(failures, { label = f .. " (chargement)", err = tostring(err) })
        end
    end

    gamePrint("[test] " .. #T.cases .. " tests dans " .. #files .. " fichiers" ..
                  (TestSession.FILTER and (", filtre « " .. TestSession.FILTER .. " »") or ""))
    for _, case in ipairs(T.cases) do
        local label = case.file .. " > " .. case.name
        if not TestSession.FILTER or label:find(TestSession.FILTER, 1, true) then
            quiet()
            Fixture.reset()
            local ok, err = xpcall(case.fn, debug.traceback)
            loud()
            if ok then
                passed = passed + 1
                gamePrint("  ok     " .. label)
            else
                table.insert(failures, { label = label, err = err })
                gamePrint("  ECHEC  " .. label)
            end
        end
    end

    for _, f in ipairs(failures) do
        gamePrint("")
        gamePrint("---- ECHEC : " .. f.label)
        gamePrint(f.err)
    end
    gamePrint("")
    gamePrint(string.format("[test] %d réussis, %d en échec (%.1f s)", passed, #failures, love.timer.getTime() - t0))
    return #failures == 0
end

return Runner
