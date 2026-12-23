-- Simulations : le jeu tourne plusieurs secondes sur de vrais niveaux
local T = require("tests.t")
local Fixture = require("tests.fixture")

local gameScreen = require("screens.gamescreen")

local function mobs()
    local list = {}
    for _, item in ipairs(ItemManager.getItems()) do
        if item.canBeAttacked and item.speed > 0 and item.name ~= "boss" then
            table.insert(list, item)
        end
    end
    return list
end

T.test("20 s de jeu sur un niveau généré, sans erreur", function()
    Fixture.buildLevel(5, 2, 3)
    gameScreen.load()
    local frame = 0
    Fixture.simulate(20, 1 / 60, function(dt)
        gameScreen.update(dt)
        frame = frame + 1
        if frame % 60 == 0 then
            gameScreen.draw()
        end
    end)
    T.near(Player.timers[5], 20, "temps du niveau", 1e-6)
end)

T.test("un monstre amené au contact du joueur l'attaque", function()
    Fixture.buildLevel(3, 2, 11)
    gameScreen.load()
    local mob = mobs()[1]
    mob.x, mob.y = Player.x + 8, Player.y
    local pv = Player.pv
    Fixture.simulate(2, 1 / 60, gameScreen.update)
    T.ok(Player.pv < pv, mob.name .. " a frappé (pv " .. Player.pv .. ")")
end)

-- Case de sol à 3-5 cases du boss, pour que le joueur soit repéré et atteignable
local function floorNearBoss()
    local bx, by = math.floor(Boss.x / TILESIZE), math.floor(Boss.y / TILESIZE)
    for r = 3, 5 do
        for dx = -r, r do
            for dy = -r, r do
                local x, y = bx + dx, by + dy
                if Map[x] and Map[x][y] and Map[x][y].type == FLOOR then
                    return x, y
                end
            end
        end
    end
    error("aucune case de sol près du boss")
end

T.test("boss : poursuite, préparation, attaques en alternance, régénération, invocations", function()
    Fixture.buildBossLevel(2, 1)
    gameScreen.load()
    local x, y = floorNearBoss()
    Player.setPosition(x * TILESIZE, y * TILESIZE)
    Player.canBeAttacked = false -- invulnérable : on n'observe que le boss

    local phases = {}
    local lastPhase = Boss.atkStatus.id
    local maxSpells = 0
    Fixture.simulate(60, 1 / 30, function(dt)
        gameScreen.update(dt)
        if Boss.atkStatus.id ~= lastPhase then
            lastPhase = Boss.atkStatus.id
            table.insert(phases, lastPhase)
        end
        local spells = 0
        for _, item in ipairs(ItemManager.getItems()) do
            if item.name == "spell" then
                spells = spells + 1
            end
        end
        maxSpells = math.max(maxSpells, spells)
    end)

    local seq = table.concat(phases, " ")
    T.ok(#phases >= 8, "au moins deux cycles : " .. seq)
    T.eq(phases[1], "prepare", seq)
    T.ok(phases[2] == "attack1" or phases[2] == "attack2", seq)
    T.eq(phases[3], "regen", seq)
    T.eq(phases[4], "seek", seq)
    T.eq(phases[5], "prepare", seq)
    T.ok(phases[6] == "attack1" or phases[6] == "attack2", seq)
    T.ok(phases[6] ~= phases[2], "les deux attaques alternent : " .. seq)
    T.eq(phases[7], "regen", seq)
    T.ok(maxSpells > 0, "des sorts lancés")
    T.ok(#Boss.slims >= 1, "au moins une invocation en 60 s")
    T.ok(Boss.pv > 0, "le boss n'a pas été touché")
end)

T.test("bug : délai des invocations du boss selon la difficulté, sans modifier DATA", function()
    local base = DATA.boss.addPopTimer
    local bonus = { [1] = 10, [2] = 5, [3] = 0 }
    for _, difficulty in ipairs({ 2, 2, 1, 1, 3 }) do -- plusieurs tentatives de suite
        Fixture.buildBossLevel(difficulty, 1)
        T.eq(Boss.addPopTimer, base + bonus[difficulty], "difficulté " .. difficulty)
    end
    T.eq(DATA.boss.addPopTimer, base, "DATA inchangé")
    -- après une invocation, le délai repart de la même valeur
    Fixture.buildBossLevel(2, 1)
    Boss.addPopTimer = 0.01
    Boss.update(0.02)
    T.eq(#Boss.slims, 1, "une invocation")
    T.eq(Boss.addPopTimer, base + bonus[2])
end)

T.test("boss : mort, effondrement puis disparition, invocations détruites", function()
    Fixture.buildBossLevel(2, 1)
    gameScreen.load()
    local slim = ItemManager.newSlim(Map.grid.x * TILESIZE, Map.grid.y * TILESIZE, 1)
    table.insert(Boss.slims, slim)
    local sword = ItemManager.newSword(0, 0, 1, 0)
    sword.atk = Boss.pv
    ItemManager.doAttack(sword, Boss)
    T.eq(Boss.pv, 0)
    T.eq(slim.actif, false, "invocation détruite")
    T.eq(Boss.actif, true, "toujours là pendant l'effondrement")
    Fixture.simulate(9, 1 / 30, gameScreen.update)
    T.eq(Boss.actif, false, "disparu après l'effondrement")
end)
