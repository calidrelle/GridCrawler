-- Combat : ItemManager.doAttack (dégâts, difficulté, mort, butin, auras infligées)
local T = require("tests.t")

local function sword(x, y)
    -- comme Player.doShoot (gameobjects/player.lua)
    local s = ItemManager.newSword(x or 0, y or 0, 1, 0)
    s.initStats(0, Player.atk, 0, 0, Player.atkRange, 0, Player.aurasToDeal)
    return s
end

T.test("un monstre inflige atk x ratio de la difficulté au joueur", function()
    local ratios = { DATA.RATIO_EASY, DATA.RATIO_NORMAL, DATA.RATIO_HARD }
    for difficulty, ratio in ipairs(ratios) do
        OPTIONS.DIFFICULTY = difficulty
        Player.pv = 100
        local slim = ItemManager.newSlim(0, 0, 1)
        T.ok(ItemManager.doAttack(slim, Player), "attaque acceptée")
        T.near(Player.pv, 100 - slim.atk * ratio, "difficulté " .. difficulty)
    end
end)

T.test("le joueur inflige ses dégâts pleins, sans ratio de difficulté", function()
    OPTIONS.DIFFICULTY = 1
    local slim = ItemManager.newSlim(0, 0, 1)
    local s = sword()
    T.eq(s.atk, Player.atk)
    T.ok(ItemManager.doAttack(s, slim))
    T.eq(slim.pv, DATA.slim.pv - Player.atk)
end)

T.test("une cible non attaquable n'est pas touchée", function()
    local gold = ItemManager.newGold(0, 0, 5)
    gold.pv = 10
    T.eq(ItemManager.doAttack(sword(), gold), false)
    T.eq(gold.pv, 10)
end)

T.test("aucune attaque quand le joueur est mort", function()
    local slim = ItemManager.newSlim(0, 0, 1)
    Player.pv = 0
    T.eq(ItemManager.doAttack(sword(), slim), false)
    T.eq(slim.pv, DATA.slim.pv)
end)

T.test("un monstre tué est désactivé, compté et lâche son butin à sa place", function()
    local slim = ItemManager.newSlim(64, 80, 1)
    slim.addPo()
    local loot = slim.lootTable[1]
    T.eq(loot.x, -1, "butin caché avant la mort")
    slim.pv = 1
    T.ok(ItemManager.doAttack(sword(), slim))
    T.eq(slim.pv, 0)
    T.eq(slim.actif, false)
    T.eq(loot.x, 64)
    T.eq(loot.y, 80)
    T.eq(Bravoure.kill100slimes.counter, 1, "compteur de l'acte des slims")
end)

T.test("les pv du joueur restent à 0 à sa mort", function()
    Player.pv = 1
    local zombie = ItemManager.newZombie(0, 0, 1)
    T.ok(ItemManager.doAttack(zombie, Player))
    T.eq(Player.pv, 0)
end)

T.test("un zombie empoisonne le joueur, un vampire le mord, un squelette le fait saigner", function()
    Player.pv = 100
    ItemManager.doAttack(ItemManager.newZombie(0, 0, 1), Player)
    ItemManager.doAttack(ItemManager.newVampire(0, 0, 1), Player)
    ItemManager.doAttack(ItemManager.newSquelette(0, 0, 1), Player)
    T.ok(table.contains(Player.auras, "Poison"))
    T.ok(table.contains(Player.auras, "Morsure"))
    T.ok(table.contains(Player.auras, "Saignement"))
end)

T.test("être touché fait perdre les actes Savonnette et Legolas", function()
    ItemManager.doAttack(ItemManager.newSlim(0, 0, 1), Player)
    T.eq(Bravoure.Savonnette.status, ACTE_LOST)
    T.eq(Bravoure.Legolas.status, ACTE_LOST)
end)
