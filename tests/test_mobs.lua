-- Monstres : statistiques (DATA + coefficient de niveau) et IA à états
local T = require("tests.t")
local Fixture = require("tests.fixture")

local MOBS = {
    { "slim", "newSlim" },
    { "goblin", "newGoblin" },
    { "zombie", "newZombie" },
    { "vampire", "newVampire" },
    { "squelette", "newSquelette" },
}

T.test("coefficient de niveau : x1 / x1,5 / x2 sur pv et atk, le reste inchangé", function()
    for level = 1, 3 do
        local coef = level * 0.5 + 0.5
        local slim = ItemManager.newSlim(0, 0, level)
        T.eq(slim.level, level)
        T.eq(slim.pv, DATA.slim.pv * coef, "pv niveau " .. level)
        T.eq(slim.pvMax, DATA.slim.pv * coef, "pvMax niveau " .. level)
        T.eq(slim.atk, DATA.slim.atk * coef, "atk niveau " .. level)
        T.eq(slim.speed, DATA.slim.speed)
        T.eq(slim.atkRange, DATA.slim.atkRange)
        T.eq(slim.detectRange, DATA.slim.detectRange)
        T.eq(slim.atkSpeed, DATA.slim.atkSpeed)
    end
end)

T.test("les 5 monstres reprennent leurs stats de DATA", function()
    for _, m in ipairs(MOBS) do
        local name, factory = m[1], m[2]
        local mob = ItemManager[factory](0, 0, 1)
        T.eq(mob.name, name)
        T.eq(mob.pv, DATA[name].pv, name .. " pv")
        T.eq(mob.atk, DATA[name].atk, name .. " atk")
        T.eq(mob.speed, DATA[name].speed, name .. " speed")
        T.eq(mob.aurasToDeal, DATA[name].auraToDeal, name .. " auras infligées")
        T.ok(mob.solid and mob.canBeAttacked and mob.canDropPage, name .. " solide, attaquable, porte des pages")
    end
end)

-- Slim seul sur une petite carte vide, joueur à `distance` pixels à sa droite
local function arena(distance)
    Map = Fixture.mapFromRows({
        "####################",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "####################",
    })
    local slim = ItemManager.newSlim(5 * TILESIZE, 4 * TILESIZE, 1)
    Player.setPosition(slim.x + distance, slim.y)
    return slim
end

T.test("IA : un monstre repère le joueur à portée de détection et le poursuit", function()
    local slim = arena(48)
    for _ = 1, 3 do
        slim.update(1 / 60) -- NONE -> CHANGEDIR -> WALK -> SEEK
    end
    T.eq(slim.state, MOBSTATES.SEEK)
    T.eq(slim.target, Player)
end)

T.test("IA : un monstre ignore le joueur hors de portée de détection", function()
    local slim = arena(200)
    for _ = 1, 10 do
        slim.update(1 / 60)
    end
    T.ok(slim.state ~= MOBSTATES.SEEK and slim.state ~= MOBSTATES.FIGHT, "état " .. slim.state)
end)

T.test("IA : au contact, le monstre attaque le joueur, puis attend son temps de recharge", function()
    local slim = arena(8)
    Player.pv = 100
    for _ = 1, 4 do
        slim.update(1 / 60) -- NONE -> CHANGEDIR -> WALK -> SEEK -> FIGHT
    end
    T.eq(slim.state, MOBSTATES.FIGHT)
    T.eq(Player.pv, 100, "pas encore de coup en entrant en combat")
    slim.update(1 / 60) -- premier coup
    local expected = 100 - slim.atk * DATA.RATIO_NORMAL
    T.near(Player.pv, expected, "un coup porté")
    T.eq(slim.cooldown, slim.atkSpeed)
    slim.update(1 / 60)
    T.near(Player.pv, expected, "pas de second coup pendant la recharge")
end)

T.test("IA : le monstre abandonne quand le joueur s'éloigne à plus de 2x sa détection", function()
    local slim = arena(48)
    for _ = 1, 3 do
        slim.update(1 / 60)
    end
    T.eq(slim.state, MOBSTATES.SEEK)
    Player.setPosition(slim.x + slim.detectRange * 2 + 20, slim.y)
    slim.update(1 / 60)
    T.eq(slim.state, MOBSTATES.CHANGEDIR)
    T.isNil(slim.target)
end)
