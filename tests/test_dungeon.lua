-- Génération des donjons : propriétés vérifiées sur plusieurs graines et niveaux
local T = require("tests.t")
local Fixture = require("tests.fixture")
local Fingerprint = require("tests.fingerprint")

local SEEDS = { 1, 2, 3, 4, 5 }
local LEVELS = { 1, 4, 7, 9 }
local MOBS = { slim = true, goblin = true, zombie = true, vampire = true, squelette = true }

local function items(name)
    local list = {}
    for _, item in ipairs(ItemManager.getItems()) do
        if (name == nil and MOBS[item.name]) or item.name == name then
            table.insert(list, item)
        end
    end
    return list
end

local function cell(item)
    return math.floor(item.x / TILESIZE), math.floor(item.y / TILESIZE)
end

-- appelle check(map, level, seed) pour chaque niveau et chaque graine
local function forEachLevel(check)
    for _, level in ipairs(LEVELS) do
        for _, seed in ipairs(SEEDS) do
            local map = Fixture.buildLevel(level, 2, seed)
            check(map, level, seed)
        end
    end
end

T.test("bords en murs, spawn et grille de sortie sur du sol", function()
    forEachLevel(function(map, level, seed)
        local ctx = " (niveau " .. level .. ", graine " .. seed .. ")"
        for x = 1, map.width do
            T.eq(map[x][1].type, WALL, "bord haut" .. ctx)
            T.eq(map[x][map.height].type, WALL, "bord bas" .. ctx)
        end
        for y = 1, map.height do
            T.eq(map[1][y].type, WALL, "bord gauche" .. ctx)
            T.eq(map[map.width][y].type, WALL, "bord droit" .. ctx)
        end
        T.eq(map[map.spawn.x][map.spawn.y].type, FLOOR, "spawn" .. ctx)
        T.eq(map[map.grid.x][map.grid.y].type, FLOOR, "grille" .. ctx)
        T.eq(#items("exit"), 1, "une grille de sortie" .. ctx)
    end)
end)

T.test("8 pages, numérotées de 1 à 8, cachées dans des objets", function()
    forEachLevel(function(map, level, seed)
        local seen = {}
        for _, item in ipairs(ItemManager.getItems()) do
            for _, loot in ipairs(item.lootTable) do
                if loot.numPage then
                    T.ok(item.canDropPage, "porteur autorisé : " .. item.name)
                    T.isNil(seen[loot.numPage], "page " .. loot.numPage .. " en double")
                    seen[loot.numPage] = true
                end
            end
        end
        for i = 1, MAX_PAGES do
            T.ok(seen[i], "page " .. i .. " (niveau " .. level .. ", graine " .. seed .. ")")
        end
    end)
end)

T.test("or total du niveau dans la fourchette de DATA", function()
    forEachLevel(function(map, level, seed)
        -- deployPieces ajoute de l'or tant que le total est sous un tirage entre MINPO et MAXPO
        T.between(map.totalGolds, DATA.MINPO, DATA.MAXPO + 30, "niveau " .. level .. ", graine " .. seed)
        T.eq(map.totalGolds, ItemManager.getPoInItems())
    end)
end)

T.test("nombre et types de monstres selon le niveau et la difficulté", function()
    for _, difficulty in ipairs({ 1, 2, 3 }) do
        for _, level in ipairs(LEVELS) do
            Fixture.buildLevel(level, difficulty, 7)
            local mobs = items()
            T.eq(#mobs, math.floor(10 + level * 1.4 + difficulty * 1.5),
                "nombre de monstres niveau " .. level .. ", difficulté " .. difficulty)
            for _, mob in ipairs(mobs) do
                local allowed = false
                for _, ml in ipairs(DATA.mobLevels) do
                    if ml[1] == mob.name and ml[2] == mob.level and ml[3] <= level and level <= ml[4] then
                        allowed = true
                    end
                end
                T.ok(allowed, mob.name .. " niveau " .. mob.level .. " autorisé au niveau " .. level)
            end
        end
    end
end)

T.test("monstres sur du sol, à plus de 15 cases du spawn", function()
    forEachLevel(function(map, level, seed)
        for _, mob in ipairs(items()) do
            local cx, cy = cell(mob)
            local ctx = mob.name .. " en " .. cx .. "," .. cy .. " (niveau " .. level .. ", graine " .. seed .. ")"
            T.eq(map[cx][cy].type, FLOOR, ctx)
            T.ok(math.dist(cx, cy, map.spawn.x, map.spawn.y) > 15, ctx)
        end
    end)
end)

T.test("décor : 15 à 25 tonneaux, 1 à 3 coffres, pics dans les couloirs", function()
    for _, difficulty in ipairs({ 1, 3 }) do
        for _, level in ipairs(LEVELS) do
            local map = Fixture.buildLevel(level, difficulty, 3)
            local ctx = " (niveau " .. level .. ", difficulté " .. difficulty .. ")"
            T.between(#items("barrel"), 15, 25, "tonneaux" .. ctx)
            T.between(#items("chest"), 1, 3, "coffres" .. ctx)
            local pics = ItemManager.getPics()
            T.eq(#pics, math.ceil((level * difficulty + 5) / 2), "pics" .. ctx)
            for _, p in ipairs(pics) do
                local cx, cy = cell(p)
                T.eq(map[cx][cy].type, CORRIDOR, "pic dans un couloir" .. ctx)
            end
        end
    end
end)

T.test("torches : sur un mur qui borde le sol d'une salle, espacées d'au moins 3 cases", function()
    forEachLevel(function(map, level, seed)
        local ctx = " (niveau " .. level .. ", graine " .. seed .. ")"
        local torches = items("torch")
        T.ok(#torches >= 3, "au moins 3 torches" .. ctx)
        for i, t in ipairs(torches) do
            local x, y = cell(t)
            T.eq(map[x][y].type, WALL, "torche sur un mur" .. ctx)
            local function floor(cx, cy) -- une torche peut être sur le mur du bord de la carte
                return map[cx] ~= nil and map[cx][cy] ~= nil and map[cx][cy].type == FLOOR
            end
            local nearFloor = floor(x - 1, y) or floor(x + 1, y) or floor(x, y - 1) or floor(x, y + 1)
            T.ok(nearFloor, "torche au bord d'une salle" .. ctx)
            for j = i + 1, #torches do
                local x2, y2 = cell(torches[j])
                T.ok(math.max(math.abs(x - x2), math.abs(y - y2)) >= 3, "torches espacées" .. ctx)
            end
        end
    end)
end)

T.test("tout est accessible : chemin du spawn à la sortie et à chaque monstre", function()
    forEachLevel(function(map, level, seed)
        local ctx = " (niveau " .. level .. ", graine " .. seed .. ")"
        T.notNil(map.pathfinder.getPath(map.spawn.x, map.spawn.y, map.grid.x, map.grid.y), "sortie" .. ctx)
        for _, mob in ipairs(items()) do
            local cx, cy = cell(mob)
            T.notNil(map.pathfinder.getPath(map.spawn.x, map.spawn.y, cx, cy), mob.name .. ctx)
        end
    end)
end)

T.test("bug : carte non carrée (80 x 40), tout reste dans les limites", function()
    for seed = 1, 5 do
        Player.level = 3
        OPTIONS.DIFFICULTY = 2
        ItemManager.reset()
        Fixture.seed(seed)
        local ok, map = pcall(require("engine.dungeonBuilder").build, 80, 40, seed)
        T.ok(ok, "génération (graine " .. seed .. ") : " .. tostring(map))
        for x = 1, 80 do
            T.isNil(map[x][41], "case hors carte en " .. x .. ",41 (graine " .. seed .. ")")
        end
        T.between(map.spawn.y, 1, 40, "spawn")
        T.between(map.grid.y, 1, 40, "sortie")
        for _, item in ipairs(ItemManager.getItems()) do
            if item.x ~= -1 then
                T.between(math.floor(item.y / TILESIZE), 1, 40, item.name .. " (graine " .. seed .. ")")
            end
        end
    end
end)

T.test("même graine, même donjon", function()
    local a = Fingerprint.map(Fixture.buildLevel(4, 2, 42))
    local b = Fingerprint.map(Fixture.buildLevel(4, 2, 42))
    T.eq(a == b, true, "empreintes identiques")
    local c = Fingerprint.map(Fixture.buildLevel(4, 2, 43))
    T.eq(a == c, false, "autre graine, autre donjon")
end)

T.test("niveau du boss : un boss loin du spawn, 8 pages", function()
    local map = Fixture.buildBossLevel(2, 1)
    local bosses = items("boss")
    T.eq(#bosses, 1)
    T.eq(map.boss, bosses[1])
    T.eq(Boss, bosses[1])
    local bx, by = cell(Boss)
    T.ok(math.dist(bx, by, map.spawn.x, map.spawn.y) > 15, "boss loin du spawn")
    local pages = 0
    for _, item in ipairs(ItemManager.getItems()) do
        for _, loot in ipairs(item.lootTable) do
            if loot.numPage then
                pages = pages + 1
            end
        end
    end
    T.eq(pages, MAX_PAGES)
    T.eq(#items("slim"), 0, "pas de monstre au départ (seulement les invocations du boss)")
end)

T.test("boutique : escalier et 3 grilles de checkpoint numérotées", function()
    ItemManager.reset()
    Map = require("engine.dungeonBuilder").buildFromTiled("maps/shop.lua")
    T.eq(#items("downstaires"), 1)
    local grids = items("grid")
    T.eq(#grids, 3)
    local numbers = {}
    for _, g in ipairs(grids) do
        numbers[g.gridNumber] = true
    end
    T.ok(numbers[1] and numbers[2] and numbers[3], "grilles 1, 2 et 3")
end)
