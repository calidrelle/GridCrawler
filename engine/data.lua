DATA = {}

DATA.barrel = {lootPoMin = 1, lootPoMax = 5}
DATA.chest = {lootPoMin = 5, lootPoMax = 15}
LEVELMAX = 10 -- rajouter des mobLevel si ça change

-- Nombre de pièces par niveau
DATA.MINPO = 145
DATA.MAXPO = 200

-- Pourcentage de chance que le vendeur n'ait rien à vendre
DATA.PCENTNOCELL = 10

-- Pourcentage de chance qu'un mob change de direction
DATA.PCENTCHANGEDIR = 2

-- RATIOS pour les niveau de diffucultés
DATA.RATIO_EASY = 0.5
DATA.RATIO_NORMAL = 0.75
DATA.RATIO_HARD = 1

-- DEFENSE du joueur : chaque point au-delà de la DEF de départ réduit les coups reçus
-- dégâts / (1 + DEF_COEF x (def - DEF_BASE)) : +1 DEF => -9%, +3 => -23%, +5 => -33%
DATA.DEF_BASE = 2
DATA.DEF_COEF = 0.1

-- ECLAIRAGE d'ambiance (engine/lighting.lua, option OPTIONS.lighting)
-- ambient : lumière entre les sources (1, 1, 1 = aucun assombrissement), un peu bleutée
-- sources : radius en pixels du monde (une case = 16), color, intensity, flicker (vacillement,
-- 0 à 1), glow (lueur ajoutée par-dessus la scène, fraction de l'intensité) et glowRadius
-- (rayon de cette lueur, défaut radius : à garder petit, une grande lueur voile la scène de gris)
DATA.LIGHT = {
    ambient = {0.68, 0.70, 0.85},
    player = {radius = 110, color = {1, 0.9, 0.75}, intensity = 0.5},
    torch = {radius = 90, color = {1, 0.62, 0.28}, intensity = 0.85, flicker = 0.15, glow = 0.35, glowRadius = 22},
    gold = {radius = 14, color = {1, 0.85, 0.3}, intensity = 0.5, glow = 0.3},
    boss = {radius = 60, color = {1, 0.35, 0.25}, intensity = 0.6, glow = 0.2, glowRadius = 24},
    spellMorsure = {radius = 26, color = {0.75, 0.35, 1}, intensity = 0.8, glow = 0.25},
    spellPoison = {radius = 26, color = {0.5, 1, 0.3}, intensity = 0.8, glow = 0.25},
    spellSaignement = {radius = 26, color = {1, 0.25, 0.25}, intensity = 0.8, glow = 0.25}
}

--[[            1 2 3 4 5 6 7 8 9
    slim1       x x x . . . . . .
    slim2       . . . x x x . . .
    slim3       . . . . . . x x x
    goblin1     . x x x . . . . .
    goblin2     . . . . x x x . .
    goblin3     . . . . . . . x x
    zombie1     . . x x x . . . .
    zombie2     . . . . . x x x .
    zombie3     . . . . . . . . x
    vampire1    . . . x x x . . .
    vampire2    . . . . . . x x x
    vampire3    . . . . . . . . x
    squelette1  . . . x x . . . .
    squelette2  . . . . . x x . .
    squelette3  . . . . . . . x x
]]

-- Format : nom_mob, liveau, from, to
DATA.mobLevels = {
    -- Slims
    {"slim", 1, 1, 3}, --
    {"slim", 2, 4, 6}, --
    {"slim", 3, 7, 9}, --
    -- Goblins
    {"goblin", 1, 2, 4}, -- 
    {"goblin", 2, 5, 7}, -- 
    {"goblin", 3, 8, 9}, --
    -- Zombies
    {"zombie", 1, 3, 5}, --
    {"zombie", 2, 6, 8}, --
    {"zombie", 3, 9, 9}, --
    -- Vampires
    {"vampire", 1, 4, 6}, --
    {"vampire", 2, 7, 9}, --
    {"vampire", 3, 8, 9}, --
    -- squelettes
    {"squelette", 1, 5, 6}, --
    {"squelette", 2, 7, 8}, --
    {"squelette", 3, 8, 9}, --
    -- BOSS
    {"boss", 1, 10, 10} --
}

---- SLIM
DATA.slim = {
    pv = 16,
    atk = 4,
    atkRange = 20,
    detectRange = 100,
    speed = 25,
    atkSpeed = 0.2,
    lootPoMin = 5,
    lootPoMax = 15,
    auraToDeal = {} -- nom, durée en seconde
}

-- GOBLIN
DATA.goblin = {
    pv = 22,
    atk = 4,
    atkRange = 20,
    detectRange = 100,
    speed = 40,
    atkSpeed = 0.15,
    lootPoMin = 10,
    lootPoMax = 15,
    auraToDeal = {}
}

-- ZOMBIE
DATA.zombie = {
    pv = 40,
    atk = 7,
    atkRange = 16,
    detectRange = 120,
    speed = 20,
    atkSpeed = 0.25,
    lootPoMin = 10,
    lootPoMax = 20,
    auraToDeal = {{"Poison", 10}}
}

-- VAMPIRE
DATA.vampire = {
    pv = 28,
    atk = 5,
    atkRange = 20,
    detectRange = 100,
    speed = 32,
    atkSpeed = 0.20,
    lootPoMin = 15,
    lootPoMax = 30,
    auraToDeal = {{"Morsure", 8}}
}

-- SQUELETTE
DATA.squelette = {
    pv = 32,
    atk = 2,
    atkRange = 20,
    detectRange = 100,
    speed = 30,
    atkSpeed = 0.25,
    lootPoMin = 15,
    lootPoMax = 30,
    auraToDeal = {{"Saignement", 5}}
}

DATA.boss = {
    pv = 400,
    atk = 40,
    atkRange = 20,
    detectRange = 200,
    speed = 40,
    atkSpeed = 1.5,
    lootPoMin = 15,
    lootPoMax = 30,
    auraToDeal = {},
    addPopTimer = 30,
    seekTime = 8
}

------------------------------------------------ BACKUP

DATA.sell1 = 0
DATA.sell2 = 0
DATA.saveFileExists = nil

DATA.SaveExists = function()
    if DATA.saveFileExists == nil then
        local info = love.filesystem.getInfo("game.sav")
        DATA.saveFileExists = info ~= nil
    end
    return DATA.saveFileExists
end

DATA.LoadGame = function()
    if not DATA.SaveExists() then
        return
    end
    local values = {}
    for line in love.filesystem.lines("game.sav") do
        table.insert(values, line)
    end

    OPTIONS.DIFFICULTY = values[1] + 0
    Player.level = values[2] + 0
    Inventory.setPo(values[3] + 0)
    Player.pvMax = values[4] + 0
    Player.atk = values[5] + 0
    Player.def = values[6] + 0
    Player.speedInit = values[7] + 0
    DATA.sell1 = values[8] + 0
    DATA.sell2 = values[9] + 0
    for i = 1, LEVELMAX do
        Player.timers[i] = values[9 + i] or 0
    end

    Player.pv = Player.pvMax
    Player.speed = Player.speedInit
    print("backup loaded")
end

DATA.SaveGame = function()
    local strOptions = ""

    local function add(value)
        strOptions = strOptions .. value .. "\n"
    end
    add(OPTIONS.DIFFICULTY)
    add(Player.level)
    add(Inventory.getPo())
    add(Player.pvMax)
    add(Player.atk)
    add(Player.def)
    add(Player.speedInit)
    add(DATA.sell1)
    add(DATA.sell2)
    for i = 1, LEVELMAX do
        add(Player.timers[i])
    end

    love.filesystem.write("game.sav", strOptions)
    GUI.addInfoBull("Progression sauvegardée", 3, HEIGHT * 4 / 5, true)
    print("backup saved")
    DATA.saveFileExists = true
end

DATA.DeleteSave = function()
    love.filesystem.remove("game.sav")
    DATA.sell1 = 0 -- pour permettre de tirer au hasard
    DATA.sell2 = 0
    DATA.saveFileExists = false
    print("backup deleted")
end
