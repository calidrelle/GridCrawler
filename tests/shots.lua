-- Harnais de capture d'écran (session de test, argument --shot=<scène>, lancé
-- par scripts/shot.py) : prépare une scène reproductible, laisse tourner la
-- vraie boucle du jeu (love.update / love.draw) quelques images à pas fixe,
-- capture l'écran dans le dossier de sauvegarde de test puis quitte.
-- Sert à vérifier le rendu (éclairage, HUD...) que les tests ne voient pas.
--
-- Syntaxe d'une scène : nom[:nombre[:nombre]][:option...]
--   level:5:12   niveau 5, graine 12 (défaut : niveau 2, graine 5)
--   torch:5:12   même niveau, joueur placé sous la torche la plus proche du spawn
--   boss:1       niveau du boss, graine 1
--   shop:3       boutique au niveau 3
--   options      écran des options
-- Options : nolight (éclairage coupé), wait=N (images jouées avant la capture)
-- Ajouter ici les scènes dont une prochaine vérification aura besoin.
local Fixture = require("tests.fixture")

local Shots = {}

local scenes = {}

scenes.level = function(level, seed)
    Fixture.buildLevel(level or 2, 2, seed or 5)
    ScreenManager.setScreen("GAME")
end

scenes.torch = function(level, seed)
    scenes.level(level, seed)
    local best, bestDist
    for _, item in ipairs(ItemManager.getItems()) do
        if item.name == "torch" then
            local d = math.dist(item.x, item.y, Player.x, Player.y)
            if not best or d < bestDist then
                best, bestDist = item, d
            end
        end
    end
    assert(best, "aucune torche dans ce niveau")
    Player.setPosition(best.x, best.y + 2 * TILESIZE)
end

scenes.boss = function(seed)
    Fixture.buildBossLevel(2, seed or 1)
    ScreenManager.setScreen("GAME")
end

scenes.shop = function(level)
    Player.level = level or 3
    ScreenManager.setScreen("VENDOR")
end

scenes.options = function()
    ScreenManager.setScreen("OPTIONS")
end

function Shots.start(spec)
    local parts = {}
    for p in spec:gmatch("[^:]+") do
        table.insert(parts, p)
    end
    local name = table.remove(parts, 1)
    local scene = scenes[name]
    assert(scene, "scène inconnue : " .. tostring(name))

    Fixture.init()
    Fixture.reset()
    local numbers, wait = {}, 30
    for _, p in ipairs(parts) do
        if tonumber(p) then
            table.insert(numbers, tonumber(p))
        elseif p == "nolight" then
            OPTIONS.lighting = false
        elseif p:sub(1, 5) == "wait=" then
            wait = tonumber(p:sub(6))
        else
            error("option de scène inconnue : " .. p)
        end
    end
    scene(unpack(numbers))

    local file = "shot-" .. spec:gsub("[^%w%-]", "_") .. ".png"
    love.filesystem.remove(file)
    local frame = 0
    local gameUpdate = love.update
    love.update = function()
        frame = frame + 1
        gameUpdate(1 / 60) -- pas fixe : même scène => même image
        if frame == wait then
            love.graphics.captureScreenshot(file) -- écrit après le love.draw de cette image
        elseif frame == wait + 3 then
            print("[shot] " .. love.filesystem.getSaveDirectory() .. "/" .. file)
            love.event.quit(0)
        end
    end
end

return Shots
