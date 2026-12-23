-- Tests de fumée : chaque écran se charge, se met à jour et se dessine sans
-- erreur, en passant par les vraies fonctions love.update / love.draw de main.lua.
local T = require("tests.t")
local Fixture = require("tests.fixture")

local function play(seconds)
    Fixture.simulate(seconds, 1 / 60, love.update)
    love.draw()
end

-- Écrans sans préparation particulière
for _, name in ipairs({ "SPLASH", "TUTO", "MENU", "OPTIONS", "KEYS", "BRAVOURE", "QUIT" }) do
    T.test("écran " .. name, function()
        ScreenManager.setScreen(name)
        play(0.5)
    end)
end

T.test("écran GAME sur un niveau généré", function()
    Fixture.buildLevel(2, 2, 5)
    ScreenManager.setScreen("GAME")
    play(1)
    T.near(Player.timers[2], 1, "temps du niveau compté", 1e-6)
end)

T.test("écran GAME au niveau du boss", function()
    Fixture.buildBossLevel(2, 1)
    ScreenManager.setScreen("GAME")
    play(1)
end)

T.test("écran VENDOR (boutique)", function()
    Player.level = 3
    ScreenManager.setScreen("VENDOR")
    T.eq(Player.inTheShop, true)
    play(0.5)
end)

T.test("écran OUTSIDE (fin de partie)", function()
    OPTIONS.DIFFICULTY = 2
    ScreenManager.setScreen("OUTSIDE")
    play(0.5)
    T.eq(Bravoure.Chevalier.status, ACTE_WIN, "acte de la difficulté Normale")
end)

T.test("NEXTLEVEL : nouveau niveau généré, sauvegarde temporaire effacée", function()
    DATA.SaveGame()
    Player.level = 2
    ScreenManager.setScreen("NEXTLEVEL")
    T.eq(DATA.SaveExists(), false)
    T.notNil(Map)
    play(0.5)
end)

T.test("NEWGAME : retour au menu avec un joueur neuf", function()
    Player.level = 6
    Inventory.setPo(500)
    ScreenManager.setScreen("NEWGAME")
    T.eq(Player.level, 1)
    T.eq(Inventory.getPo(), 0)
    T.eq(OPTIONS.DIFFICULTY, 0)
    play(0.5)
end)
