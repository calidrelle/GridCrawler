-- Joueur : déplacements, collisions, saut, tir, régénération (touches simulées)
local T = require("tests.t")
local Fixture = require("tests.fixture")
require("engine.dungeonBuilder") -- définit MAX_PAGES

local DT = 1 / 60

-- Salle vide de 18 x 6 cases de sol, joueur près du mur de gauche
local function room()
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
    Player.setPosition(2 * TILESIZE, 3 * TILESIZE)
end

local function run(seconds)
    Fixture.simulate(seconds, DT, Player.update)
end

T.test("déplacement : speedInit pixels par seconde en ligne droite", function()
    room()
    local x0, y0 = Player.x, Player.y
    Fixture.press(OPTIONS.RIGHT)
    run(1)
    T.near(Player.x - x0, Player.speedInit, "vers la droite", 1e-6)
    T.eq(Player.y, y0)
    T.eq(Player.flip, false)
    Fixture.press(OPTIONS.LEFT)
    run(0.5)
    T.near(Player.x - x0, Player.speedInit / 2, "puis vers la gauche", 1e-6)
    T.eq(Player.flip, true)
end)

T.test("déplacement : vitesse normalisée en diagonale (x 0,707)", function()
    room()
    local x0, y0 = Player.x, Player.y
    Fixture.press(OPTIONS.RIGHT, OPTIONS.DOWN)
    run(0.5)
    T.near(Player.x - x0, Player.speedInit * 0.707 * 0.5, "x", 1e-6)
    T.near(Player.y - y0, Player.speedInit * 0.707 * 0.5, "y", 1e-6)
end)

T.test("déplacement : arrêté par les murs", function()
    room()
    Fixture.press(OPTIONS.RIGHT)
    run(5)
    -- mur à la colonne 20 (x = 20 * 16) ; boîte de collision du joueur : bounds
    local right = Player.x + Player.bounds.x + Player.bounds.width
    T.ok(right < 20 * TILESIZE, "bord droit " .. right .. " avant le mur")
    T.ok(right > 20 * TILESIZE - 4, "bord droit " .. right .. " contre le mur")
    Fixture.press(OPTIONS.UP)
    run(3)
    T.ok(Player.y + Player.bounds.y >= 2 * TILESIZE, "arrêté par le mur du haut")
end)

T.test("déplacement : arrêté par un objet solide (tonneau)", function()
    room()
    ItemManager.newBarrel(6 * TILESIZE, 3 * TILESIZE)
    Fixture.press(OPTIONS.RIGHT)
    run(3)
    T.ok(Player.x + Player.bounds.x + Player.bounds.width <= 6 * TILESIZE + 1, "bloqué avant le tonneau")
end)

T.test("saut : coûte 30 d'endurance et accélère pendant 0,15 s", function()
    room()
    Fixture.press(OPTIONS.JUMP)
    Player.update(DT)
    T.eq(Player.stamina, 100 - STAMINA_JUMP)
    T.ok(Player.jumpingTimer > 0)
    T.eq(Player.speed, 300)
    run(0.2)
    T.eq(Player.jumpingTimer, 0)
    T.eq(Player.speed, Player.speedInit)
end)

T.test("saut : touche maintenue = un seul saut, pas de saut sans endurance", function()
    room()
    Fixture.press(OPTIONS.JUMP)
    run(0.5)
    T.near(Player.stamina, 100 - STAMINA_JUMP + Player.regenStamina * (0.5 - DT), "un seul saut", 1e-6)
    Fixture.releaseAll()
    Player.stamina = STAMINA_JUMP - 1
    Fixture.press(OPTIONS.JUMP)
    Player.update(DT)
    T.eq(Player.jumpingTimer, 0, "pas de saut")
end)

T.test("tir : une épée par appui, 10 d'endurance chacune", function()
    room()
    local function swords()
        local n = 0
        for _, item in ipairs(ItemManager.getItems()) do
            if item.name == "sword" then
                n = n + 1
            end
        end
        return n
    end
    Fixture.press(OPTIONS.FIRE)
    Player.update(DT)
    Player.update(DT)
    T.eq(swords(), 1, "touche maintenue : un seul tir")
    T.near(Player.stamina, 100 - STAMINA_FIRE + Player.regenStamina * DT, "endurance", 1e-6)
    Fixture.releaseAll()
    Player.update(DT)
    Fixture.press(OPTIONS.FIRE)
    Player.update(DT)
    T.eq(swords(), 2, "nouvel appui : nouveau tir")
end)

T.test("tir : l'épée tue un slim placé devant le joueur", function()
    room()
    local slim = ItemManager.newSlim(Player.x + 20, Player.y, 1)
    slim.state = MOBSTATES.MANAGED -- immobile, pour ne tester que le tir
    local shots = 0
    for frame = 1, 600 do
        if frame % 2 == 1 then
            Fixture.press(OPTIONS.FIRE)
            shots = shots + 1
        else
            Fixture.releaseAll()
        end
        Player.update(DT)
        ItemManager.update(DT)
        if not slim.actif then
            break
        end
    end
    T.eq(slim.actif, false, "slim tué")
    T.ok(shots <= 10, "en " .. shots .. " tirs au plus")
end)

T.test("régénération de vie seulement quand l'endurance est pleine", function()
    room()
    Player.pv = 5
    Player.stamina = 50
    Player.update(1)
    T.eq(Player.pv, 5, "endurance pas pleine : pas de régénération")
    Player.stamina = 100
    Player.update(1)
    T.near(Player.pv, 5 + Player.regenPv, "régénération", 1e-9)
end)

T.test("8 pages ramassées : la grille s'ouvre", function()
    room()
    for i = 1, MAX_PAGES do
        Inventory.addItem(ItemManager.newPage(-1, -1, i), 1)
    end
    T.eq(Player.gridOpened, false)
    Player.update(DT)
    T.eq(Player.gridOpened, true)
end)

T.test("bug : la fiche perso ne recharge pas d'image à chaque affichage", function()
    local loads = Fixture.spy(love.graphics, "newImage")
    Player.drawFichePerso()
    Player.drawFichePerso()
    T.eq(#loads.calls, 0)
end)

T.test("mort : animation jouée, puis Game Over", function()
    room()
    Player.pv = 0
    Player.update(DT)
    T.eq(Player.currentAnim, Player.animDeath)
    T.eq(GameOver.status, false)
    run(3)
    T.eq(GameOver.status, true)
end)
