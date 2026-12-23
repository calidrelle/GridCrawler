-- Sauvegardes : game.sav (progression), keys.sav (checkpoints), options.sav
-- Toujours dans l'identité de test (GridCrawler-tests), jamais celle du joueur.
local T = require("tests.t")

T.test("le dossier de sauvegarde est celui de la session de test", function()
    T.ok(love.filesystem.getSaveDirectory():find("GridCrawler-tests", 1, true),
        love.filesystem.getSaveDirectory())
end)

T.test("game.sav : sauvegarde puis chargement redonnent la progression", function()
    OPTIONS.DIFFICULTY = 3
    Player.level = 6
    Inventory.setPo(321)
    Player.pvMax, Player.atk, Player.def, Player.speedInit = 14, 7, 3, 130.5
    DATA.sell1, DATA.sell2 = 2, 4
    for i = 1, LEVELMAX do
        Player.timers[i] = i * 10 + 0.5
    end
    DATA.SaveGame()
    T.ok(DATA.SaveExists())

    Player.createNew()
    OPTIONS.DIFFICULTY = 1
    DATA.sell1, DATA.sell2 = 0, 0
    DATA.LoadGame()

    T.eq(OPTIONS.DIFFICULTY, 3)
    T.eq(Player.level, 6)
    T.eq(Inventory.getPo(), 321)
    T.eq(Player.pvMax, 14)
    T.eq(Player.pv, 14, "pv remis au max")
    T.eq(Player.atk, 7)
    T.eq(Player.def, 3)
    T.eq(Player.speedInit, 130.5)
    T.eq(Player.speed, 130.5)
    T.eq(DATA.sell1, 2)
    T.eq(DATA.sell2, 4)
    for i = 1, LEVELMAX do
        T.eq(tonumber(Player.timers[i]), i * 10 + 0.5, "timer niveau " .. i)
    end
end)

T.test("game.sav : DeleteSave efface la sauvegarde et le tirage de la boutique", function()
    DATA.sell1, DATA.sell2 = 1, 3
    DATA.SaveGame()
    DATA.DeleteSave()
    T.eq(DATA.SaveExists(), false)
    T.isNil(love.filesystem.getInfo("game.sav"))
    T.eq(DATA.sell1, 0)
    T.eq(DATA.sell2, 0)
end)

T.test("clés : addKey mémorise un instantané, useKey le restaure", function()
    OPTIONS.DIFFICULTY = 2
    Player.level = 4
    Player.pvMax, Player.atk, Player.def, Player.speedInit = 12, 5, 2, 120
    Inventory.setPo(150)
    Player.addKey(1)

    Player.level = 6
    Player.pvMax, Player.pv, Player.atk, Player.def, Player.speedInit = 20, 3, 9, 6, 150
    Inventory.setPo(999)
    Player.useKey(1)

    T.eq(Player.level, 4)
    T.eq(Player.pvMax, 12)
    T.eq(Player.pv, 12, "vie remise au max")
    T.eq(Player.atk, 5)
    T.eq(Player.def, 2)
    T.eq(Player.speedInit, 120)
    T.eq(Inventory.getPo(), 150)
end)

T.test("clés : propres à chaque difficulté", function()
    OPTIONS.DIFFICULTY = 2
    Player.addKey(1)
    T.ok(Player.hasKey(1))
    T.ok(Player.hasKey(1, 2))
    T.ok(not Player.hasKey(1, 1), "pas en Facile")
    T.ok(not Player.hasKey(1, 3), "pas en Difficile")
    T.ok(not Player.hasKey(2), "pas la clé 2")
end)

T.test("clés : relues depuis keys.sav", function()
    OPTIONS.DIFFICULTY = 3
    Player.level = 7
    Player.addKey(2)
    Player.keys = {}
    T.ok(not Player.hasKey(2))
    Player.loadKeys()
    T.ok(Player.hasKey(2))
    T.eq(Player.keys.hard2.level, 7)
end)

T.test("clés : obtenir une clé affiche sa notification (acte non sauvegardé)", function()
    Player.addKey(3)
    T.eq(Bravoure.Clef3.status, ACTE_WIN)
end)

T.test("bug : la touche de la fiche perso est sauvegardée dans options.sav", function()
    OPTIONS.SHOWCARAC = "c"
    OPTIONS.save()
    OPTIONS.SHOWCARAC = "tab"
    OPTIONS.load()
    T.eq(OPTIONS.SHOWCARAC, "c")
end)

T.test("options.sav d'une ancienne version (sans la touche de la fiche perso) : touche par défaut", function()
    love.filesystem.write("options.sav", "50\n0\n3\nz\ns\nq\nd\nspace\nrctrl\n")
    OPTIONS.load()
    T.eq(OPTIONS.SHOWCARAC, "tab")
    T.eq(OPTIONS.FIRE, "rctrl")
end)

T.test("volume de la musique : courbe quadratique (crans réguliers à l'oreille)", function()
    for _, c in ipairs({ { 0, 0 }, { 10, 0.01 }, { 50, 0.25 }, { 100, 1 } }) do
        OPTIONS.volume = c[1]
        T.near(OPTIONS.musicVolume(), c[2], "réglage " .. c[1])
    end
end)

T.test("volume de la musique : la courbe est appliquée en boutique et en fin de partie", function()
    OPTIONS.volume = 50
    Player.level = 3
    ScreenManager.setScreen("VENDOR")
    T.near(MUSICPLAYER:getVolume(), 0.25, "boutique")
    ScreenManager.setScreen("OUTSIDE")
    T.near(MUSICPLAYER:getVolume(), 0.25, "fin de partie")
end)

T.test("volume des effets : à fond par défaut, même courbe quadratique, appliqué à tous les sons", function()
    T.eq(OPTIONS.sfx, 100, "défaut")
    T.near(OPTIONS.sfxVolume(), 1)
    OPTIONS.sfx = 50
    T.near(OPTIONS.sfxVolume(), 0.25)
    Assets.applySfxVolume()
    for _, name in ipairs({ "snd_hurt", "snd_loot", "snd_btnClicked", "snd_boss_death" }) do
        T.near(Assets[name]:getVolume(), 0.25, name)
    end
    T.near(MUSICPLAYER:getVolume(), OPTIONS.musicVolume(), "la musique garde son propre réglage")
end)

T.test("volume général : multiplie la musique et les effets, avec la même courbe", function()
    T.eq(OPTIONS.master, 100, "défaut")
    OPTIONS.master, OPTIONS.volume, OPTIONS.sfx = 50, 100, 100
    T.near(OPTIONS.musicVolume(), 0.25)
    T.near(OPTIONS.sfxVolume(), 0.25)
    OPTIONS.volume, OPTIONS.sfx = 50, 30
    T.near(OPTIONS.musicVolume(), 0.25 * 0.25)
    T.near(OPTIONS.sfxVolume(), 0.25 * 0.09)
    OPTIONS.applyVolumes()
    T.near(MUSICPLAYER:getVolume(), 0.25 * 0.25, "musique en cours")
    T.near(Assets.snd_hurt:getVolume(), 0.25 * 0.09, "effets")
    OPTIONS.master = 0
    T.eq(OPTIONS.musicVolume(), 0)
    T.eq(OPTIONS.sfxVolume(), 0)
end)

T.test("options.sav : volumes général et des effets sauvegardés, appliqués au chargement", function()
    OPTIONS.master, OPTIONS.sfx = 40, 30
    OPTIONS.save()
    OPTIONS.master, OPTIONS.sfx = 100, 100
    Assets.applySfxVolume()
    OPTIONS.load()
    T.eq(OPTIONS.master, 40)
    T.eq(OPTIONS.sfx, 30)
    T.near(Assets.snd_hurt:getVolume(), 0.16 * 0.09)
end)

T.test("options.sav d'une ancienne version (sans volumes général ni effets) : à fond", function()
    love.filesystem.write("options.sav", "50\n0\n3\nz\ns\nq\nd\nspace\nrctrl\ntab\n1\n")
    OPTIONS.master, OPTIONS.sfx = 20, 20
    OPTIONS.load()
    T.eq(OPTIONS.master, 100)
    T.eq(OPTIONS.sfx, 100)
    T.eq(OPTIONS.volume, 50, "musique")
end)

T.test("options.sav : l'option d'éclairage est sauvegardée", function()
    T.eq(OPTIONS.lighting, true, "active par défaut")
    OPTIONS.lighting = false
    OPTIONS.save()
    OPTIONS.lighting = true
    OPTIONS.load()
    T.eq(OPTIONS.lighting, false)
end)

T.test("options.sav d'une ancienne version (sans l'option d'éclairage) : éclairage actif", function()
    love.filesystem.write("options.sav", "50\n0\n3\nz\ns\nq\nd\nspace\nrctrl\ntab\n")
    OPTIONS.lighting = false
    OPTIONS.load()
    T.eq(OPTIONS.lighting, true)
end)

T.test("options.sav : volume, plein écran, échelle et touches relus", function()
    OPTIONS.volume = 30
    OPTIONS.fullscreen = false
    OPTIONS.UP, OPTIONS.DOWN, OPTIONS.LEFT, OPTIONS.RIGHT = "w", "x", "a", "e"
    OPTIONS.JUMP, OPTIONS.FIRE = "j", "f"
    OPTIONS.save()

    OPTIONS.volume = 80
    OPTIONS.UP, OPTIONS.DOWN, OPTIONS.LEFT, OPTIONS.RIGHT = "z", "s", "q", "d"
    OPTIONS.JUMP, OPTIONS.FIRE = "space", "rctrl"
    OPTIONS.load()

    T.eq(OPTIONS.volume, 30)
    T.eq(OPTIONS.fullscreen, false)
    T.eq(SCALE, 3)
    T.eq(OPTIONS.UP, "w")
    T.eq(OPTIONS.DOWN, "x")
    T.eq(OPTIONS.LEFT, "a")
    T.eq(OPTIONS.RIGHT, "e")
    T.eq(OPTIONS.JUMP, "j")
    T.eq(OPTIONS.FIRE, "f")
end)
