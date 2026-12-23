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

local MOBS = { slim = true, goblin = true, zombie = true, vampire = true, squelette = true }

local function countMobs()
    local n = 0
    for _, item in ipairs(ItemManager.getItems()) do
        if MOBS[item.name] then
            n = n + 1
        end
    end
    return n
end

T.test("bug : l'image de Game Over n'est dessinée qu'après la mort du joueur", function()
    Fixture.buildLevel(2, 2, 5)
    local gameScreen = require("screens.gamescreen")
    gameScreen.load()
    local draws = Fixture.spy(love.graphics, "draw")
    local function gameOverDrawn()
        for _, call in ipairs(draws.calls) do
            if call[1] == Assets.GameOver then
                return true
            end
        end
        return false
    end
    gameScreen.draw()
    T.eq(gameOverDrawn(), false, "partie en cours")
    GameOver.status = true
    GameOver.timer = 1
    gameScreen.draw()
    T.eq(gameOverDrawn(), true, "après la mort")
end)

T.test("bug : après un Game Over, le niveau 1 suit la difficulté choisie ensuite", function()
    OPTIONS.DIFFICULTY = 3
    require("screens.gamescreen").restartGame() -- bouton « Rejouer » ou NEWGAME
    OPTIONS.DIFFICULTY = 1 -- choix « Facile » au menu
    ScreenManager.setScreen("GAME")
    T.eq(countMobs(), math.floor(10 + 1 * 1.4 + 1 * 1.5), "monstres du mode Facile")
    T.eq(#ItemManager.getPics(), math.ceil((1 * 1 + 5) / 2), "pics du mode Facile")
end)

T.test("bug : la boutique repart d'une liste d'améliorations vide à chaque visite", function()
    DATA.sell1, DATA.sell2 = 1, 2
    ScreenManager.setScreen("VENDOR")
    ScreenManager.setScreen("VENDOR")
    T.eq(#require("screens.shopscreen").getStats(), 2)
end)

T.test("bug : images et sons chargés une seule fois, pas à chaque niveau ni après un Game Over", function()
    local inits = Fixture.spy(Assets, "init")
    Player.level = 2
    ScreenManager.setScreen("NEXTLEVEL")
    require("screens.gamescreen").restartGame()
    T.eq(#inits.calls, 0)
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
