-- Session de test (tests automatisés lancés par Claude) : un seul interrupteur,
-- décidé une fois au lancement, lu par conf.lua et main.lua.
-- Actif avec la variable d'environnement GRIDCRAWLER_TEST=1 ou l'argument --test.
-- En session de test : sauvegardes séparées (identité "GridCrawler-tests"),
-- fenêtre fixe et placée, son coupé, manette non initialisée, et main.lua lance
-- les tests (tests/runner.lua) au lieu du jeu. Voir CLAUDE.md, "Tests automatisés".
local S = {}

S.TEST = os.getenv("GRIDCRAWLER_TEST") == "1"
S.UPDATE_SNAPSHOTS = false -- --update-snapshots : réécrit les références de tests/snapshots/
S.FILTER = nil -- --filter=texte : ne lance que les tests dont le nom contient ce texte
S.SHOT = nil -- --shot=scène : capture d'écran d'une scène au lieu des tests (tests/shots.lua)

for _, a in ipairs(arg or {}) do
    if a == "--test" then
        S.TEST = true
    elseif a == "--update-snapshots" then
        S.UPDATE_SNAPSHOTS = true
    elseif a:sub(1, 9) == "--filter=" then
        S.FILTER = a:sub(10)
    elseif a:sub(1, 7) == "--shot=" then
        S.SHOT = a:sub(8)
        S.TEST = true
    end
end

S.IDENTITY = "GridCrawler-tests"
S.WINDOW_W, S.WINDOW_H = 1280, 768 -- taille de la fenêtre du jeu (screens/optionsscreen.lua)

-- Position de la fenêtre : en haut à gauche de l'écran du poste de dev, à droite
-- de l'explorateur de VS Code, pour laisser le chat de Claude Code visible (même
-- position que les sessions de test de SpaceTaxi).
S.WINDOW_POS = { 210, 207 }

-- Premier plan (Windows) : la fenêtre du jeu GARDE le premier plan, SAUF si la
-- fenêtre qui l'avait au lancement est une vidéo YouTube (titre contenant
-- « YouTube ») : on le lui rend. GRIDCRAWLER_FOCUS=1 : toujours garder ;
-- GRIDCRAWLER_FOCUS=0 : toujours rendre. La fenêtre au premier plan est lue au
-- CHARGEMENT de ce module (depuis conf.lua), avant l'ouverture de la fenêtre du jeu.
local user32, ffi
if S.TEST and jit and jit.os == "Windows" and os.getenv("GRIDCRAWLER_FOCUS") ~= "1" then
    local ok
    ok, ffi = pcall(require, "ffi")
    if ok then
        pcall(ffi.cdef, [[ void* GetForegroundWindow(void); int SetForegroundWindow(void* hWnd); void* GetConsoleWindow(void);
            int GetWindowTextW(void* hWnd, uint16_t* lpString, int nMaxCount); ]])
        local ok2, lib = pcall(ffi.load, "user32")
        if ok2 then
            user32 = lib
        end
    end
end

local prevForeground = user32 and user32.GetForegroundWindow() or nil
-- notre propre console (lovec.exe lancé sans CREATE_NO_WINDOW) : pas la bonne fenêtre
if user32 then
    local okc, con = pcall(function()
        return ffi.C.GetConsoleWindow()
    end)
    if okc and con ~= nil and con ~= ffi.NULL and con == prevForeground then
        prevForeground = nil
    end
end

-- Titre d'une fenêtre (caractères non ASCII remplacés par « ? » : on ne cherche qu'un mot ASCII)
local function windowTitle(hwnd)
    if not (user32 and hwnd ~= nil and hwnd ~= ffi.NULL) then
        return ""
    end
    local buf = ffi.new("uint16_t[512]")
    local n = user32.GetWindowTextW(hwnd, buf, 512)
    local t = {}
    for i = 0, n - 1 do
        t[#t + 1] = buf[i] < 128 and string.char(buf[i]) or "?"
    end
    return table.concat(t)
end

local prevTitle = windowTitle(prevForeground)
if os.getenv("GRIDCRAWLER_FOCUS") ~= "0" and not prevTitle:find("YouTube", 1, true) then
    prevForeground = nil
end
S.focusPolicy = prevForeground and ("rendu à « " .. prevTitle .. " »") or "gardé par le jeu"

-- Appelée par main.lua une fois la fenêtre ouverte : position fixe (un setMode
-- recentre la fenêtre), puis premier plan rendu si besoin (attente bornée).
function S.prepareWindow()
    print("[test] session de test, premier plan " .. S.focusPolicy)
    love.window.setPosition(S.WINDOW_POS[1], S.WINDOW_POS[2])
    if not (user32 and prevForeground) then
        return
    end
    for _ = 1, 20 do
        love.event.pump()
        if love.window.hasFocus() then
            user32.SetForegroundWindow(prevForeground)
            return
        end
        love.timer.sleep(0.05)
    end
end

-- En session de test, une erreur Lua ne doit pas laisser l'écran d'erreur de LÖVE
-- ouvert (le processus attendrait indéfiniment) : on l'écrit et on quitte (code 3).
function S.errorhandler(msg)
    print(debug.traceback("[test] ERREUR LUA : " .. tostring(msg), 2))
    return function()
        return 3
    end
end

return S
