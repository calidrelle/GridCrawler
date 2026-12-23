-- Remise à zéro de l'état global du jeu entre deux tests, et construction de
-- niveaux reproductibles (graine fixée). Le jeu repose sur des globales
-- (Player, ItemManager, DATA, Map, Bravoure...) : sans cette remise à zéro, un
-- test hériterait de l'état laissé par le précédent.
local Fixture = {}

local SAVE_FILES = { "game.sav", "keys.sav", "bravoure.sav.txt", "options.sav" }

local dataBackup, optionsBackup, scaleBackup

local function deepcopy(v)
    if type(v) ~= "table" then
        return v
    end
    local copy = {}
    for k, val in pairs(v) do
        copy[k] = deepcopy(val)
    end
    return copy
end

-- remet dst dans l'état de src (sans changer l'identité de la table dst)
local function restore(dst, src)
    for k in pairs(dst) do
        if src[k] == nil then
            dst[k] = nil
        end
    end
    for k, v in pairs(src) do
        dst[k] = deepcopy(v)
    end
end

-- Appelée une fois, avant le premier test : mémorise l'état d'origine
function Fixture.init()
    dataBackup = deepcopy(DATA)
    optionsBackup = deepcopy(OPTIONS)
    scaleBackup = SCALE
end

-- Graine des deux générateurs utilisés par le jeu (math.random et love.math.random)
function Fixture.seed(seed)
    math.randomseed(seed)
    love.math.setRandomSeed(seed)
end

-- Touches maintenues simulées : le jeu lit le clavier par love.keyboard.isDown,
-- qu'on remplace le temps d'un test. Ex. Fixture.press(OPTIONS.RIGHT, OPTIONS.FIRE)
function Fixture.press(...)
    local pressed = {}
    for _, k in ipairs({ ... }) do
        pressed[k] = true
    end
    love.keyboard.isDown = function(...)
        for _, k in ipairs({ ... }) do
            if pressed[k] then
                return true
            end
        end
        return false
    end
end

-- Plus aucune touche enfoncée (ni simulée, ni réelle)
function Fixture.releaseAll()
    Fixture.press()
end

-- Espion : remplace tbl[key] par une fonction qui note ses arguments dans
-- spy.calls puis appelle l'originale. Restauré automatiquement au test suivant.
-- Ex. local loads = Fixture.spy(love.graphics, "newImage") ... T.eq(#loads.calls, 0)
local spies = {}
function Fixture.spy(tbl, key)
    local original = tbl[key]
    local spy = { calls = {} }
    table.insert(spies, { tbl = tbl, key = key, original = original })
    tbl[key] = function(...)
        table.insert(spy.calls, { ... })
        return original(...)
    end
    return spy
end

local function restoreSpies()
    for i = #spies, 1, -1 do
        spies[i].tbl[spies[i].key] = spies[i].original
        spies[i] = nil
    end
end

-- Appelée avant chaque test
function Fixture.reset()
    restoreSpies()
    Fixture.releaseAll() -- le clavier réel n'influence jamais un test
    Fixture.seed(1)
    restore(DATA, dataBackup)
    restore(OPTIONS, optionsBackup)
    OPTIONS.applyVolumes() -- volumes de la musique et des sons remis aux réglages par défaut
    SCALE = scaleBackup
    OPTIONS.DIFFICULTY = 2
    for _, f in ipairs(SAVE_FILES) do
        love.filesystem.remove(f) -- identité de test : jamais les fichiers du joueur
    end

    ItemManager.reset()
    AurasManager.reset()
    Effects.init()
    GUI.init()

    Player.keys = {}
    Player.createNew()
    Player.dx, Player.dy = 0, 0
    Player.flip = false
    Player.inTheShop = false
    -- player.lua retient dans des locales si saut et tir étaient enfoncés (canJump,
    -- firePressed) : une image sans touche, de durée nulle, les relâche
    Player.update(0)

    for _, acte in ipairs(Bravoure.getActes()) do
        acte.status = ACTE_NA
        acte.dateRealisation = ""
        acte.counter = 0
        acte.displayed = false
        acte.timerDisplay = 0
    end

    Map = nil
    Boss = nil
    GameOver.status = false
    GameOver.timer = 0
    ScreenManager.started = false
end

-- Niveau procédural reproductible : même niveau, difficulté et graine => même donjon
function Fixture.buildLevel(level, difficulty, seed)
    Player.level = level
    OPTIONS.DIFFICULTY = difficulty
    ItemManager.reset()
    Fixture.seed(seed)
    Map = require("engine.dungeonBuilder").build(60, 60, seed)
    Boss = Map.boss
    Player.setPosition(Map.spawn.x * TILESIZE, Map.spawn.y * TILESIZE)
    return Map
end

-- Niveau du boss (carte Tiled) reproductible
function Fixture.buildBossLevel(difficulty, seed)
    Player.level = LEVELMAX
    OPTIONS.DIFFICULTY = difficulty
    ItemManager.reset()
    Fixture.seed(seed)
    local builder = require("engine.dungeonBuilder")
    Map = builder.buildFromTiled("maps/boss.lua")
    builder.createBoss()
    Boss = Map.boss
    Player.setPosition(Map.spawn.x * TILESIZE, Map.spawn.y * TILESIZE)
    return Map
end

-- Petite carte faite à la main pour les tests : une chaîne par ligne,
-- '#' = mur, '.' = sol. Avec collideAt et pathfinder, comme une vraie carte.
function Fixture.mapFromRows(rows)
    local map = { width = #rows[1], height = #rows }
    for x = 1, map.width do
        map[x] = {}
        for y = 1, map.height do
            local wall = rows[y]:sub(x, x) == "#"
            map[x][y] = require("engine.tile").create(wall and WALL or FLOOR)
        end
    end
    map.collideAt = function(px, py)
        local tx, ty = math.floor(px / TILESIZE), math.floor(py / TILESIZE)
        if tx < 1 or ty < 1 or tx > map.width or ty > map.height then
            return true
        end
        return map[tx][ty].type == WALL
    end
    map.pathfinder = require("engine.pathfinder").create(map)
    map.spawn = { x = 2, y = 2, room = 1 }
    map.grid = { x = 2, y = 2, room = 1 }
    return map
end

-- Avance le jeu de `seconds` secondes au pas `dt` en appelant `step(dt)`
function Fixture.simulate(seconds, dt, step)
    local frames = math.floor(seconds / dt + 0.5)
    for _ = 1, frames do
        step(dt)
    end
end

return Fixture
