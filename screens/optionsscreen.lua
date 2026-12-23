local this = {}

OPTIONS = {}
OPTIONS.master = 100 -- volume général (0 à 100), multiplie la musique et les effets
OPTIONS.volume = 50 -- volume de la musique (0 à 100)
OPTIONS.sfx = 100 -- volume des effets sonores (0 à 100)
OPTIONS.fullscreen = false
OPTIONS.lighting = true -- éclairage d'ambiance en jeu (engine/lighting.lua)
SCALE = 3
OPTIONS.DIFFICULTY = 0

love.window.setMode(1280, 768)

-- Volumes réellement appliqués (0 à 1) : chaque réglage (0 à 100) passe par une courbe
-- quadratique, car l'oreille perçoit le volume de façon logarithmique. Avec des crans
-- de 10 %, chaque cran s'entend à peu près pareil (50 % => -12 dB au lieu de -6 dB).
-- Le volume général multiplie celui de la musique et celui des effets.
local function volumeCurve(setting)
    return (setting / 100) ^ 2
end

OPTIONS.musicVolume = function()
    return volumeCurve(OPTIONS.master) * volumeCurve(OPTIONS.volume)
end

OPTIONS.sfxVolume = function()
    return volumeCurve(OPTIONS.master) * volumeCurve(OPTIONS.sfx)
end

-- Applique les volumes à la musique en cours et à tous les effets sonores
OPTIONS.applyVolumes = function()
    if MUSICPLAYER then
        MUSICPLAYER:setVolume(OPTIONS.musicVolume())
    end
    Assets.applySfxVolume()
end

OPTIONS.applyValues = function()
    love.window.setFullscreen(OPTIONS.fullscreen)
    WIDTH = love.graphics.getWidth()
    HEIGHT = love.graphics.getHeight()
    PIXELLARGE = (WIDTH - 100 * SCALE)
    print(PIXELLARGE .. " x " .. HEIGHT .. ", scale : " .. SCALE)
end

OPTIONS.save = function()
    local strOptions = ""
    local add = function(value)
        strOptions = strOptions .. value .. "\n"
    end
    local boolToStr = function(value)
        if value then
            return 1
        else
            return 0
        end
    end
    add(OPTIONS.volume)
    add(boolToStr(OPTIONS.fullscreen))
    add(SCALE)
    add(OPTIONS.UP)
    add(OPTIONS.DOWN)
    add(OPTIONS.LEFT)
    add(OPTIONS.RIGHT)
    add(OPTIONS.JUMP)
    add(OPTIONS.FIRE)
    add(OPTIONS.SHOWCARAC)
    add(boolToStr(OPTIONS.lighting))
    add(OPTIONS.sfx)
    add(OPTIONS.master)

    love.filesystem.write("options.sav", strOptions)
    GUI.addInfoBull("Options sauvegardées", 3, HEIGHT - 200, true)
end

OPTIONS.load = function()
    local info = love.filesystem.getInfo("options.sav")
    if info == nil then
        return
    end

    local opt = {}
    for line in love.filesystem.lines("options.sav") do
        table.insert(opt, line)
    end
    OPTIONS.volume = opt[1] + 0
    OPTIONS.fullscreen = (opt[2] == "1")
    SCALE = opt[3] + 0
    OPTIONS.UP = opt[4]
    OPTIONS.DOWN = opt[5]
    OPTIONS.LEFT = opt[6]
    OPTIONS.RIGHT = opt[7]
    OPTIONS.JUMP = opt[8]
    OPTIONS.FIRE = opt[9]
    if opt[10] ~= nil and opt[10] ~= "" then -- absente des options.sav des anciennes versions
        OPTIONS.SHOWCARAC = opt[10]
    end
    if opt[11] ~= nil and opt[11] ~= "" then -- absente des options.sav des anciennes versions
        OPTIONS.lighting = (opt[11] == "1")
    else
        OPTIONS.lighting = true
    end
    -- volumes des effets et général : absents des anciens options.sav (à fond)
    OPTIONS.sfx = (opt[12] ~= nil and opt[12] ~= "") and (opt[12] + 0) or 100
    OPTIONS.master = (opt[13] ~= nil and opt[13] ~= "") and (opt[13] + 0) or 100
    OPTIONS.applyVolumes()
    OPTIONS.applyValues()
end

---------------------------------------------------------
local btnBack
local btnMasterInc
local btnMasterDec
local btnVolInc
local btnVolDec
local btnSfxInc
local btnSfxDec
local btnFullscreen
local btnLighting
local btnScale3
local btnScale4
local btnKeyOptions

local xpos
local ypos
local yVolumes -- ordonnées des boutons Général, Musique, Effets (barre de niveau 30 px au-dessus)

this.load = function()
    GUI.reset()
    xpos = (WIDTH - 140 * SCALE) / 2
    local btnH = Assets.button:getHeight() * SCALE
    ypos = HEIGHT / 3 - 40
    -- volumes : le général, puis en dessous la musique et les effets
    yVolumes = { ypos, ypos + btnH + 45, ypos + 2 * (btnH + 45) }
    btnMasterDec = GUI.addButton("Général -", xpos, yVolumes[1])
    btnMasterInc = GUI.addButton("Général +", xpos + 80 * SCALE, yVolumes[1])
    btnVolDec = GUI.addButton("Musique -", xpos, yVolumes[2])
    btnVolInc = GUI.addButton("Musique +", xpos + 80 * SCALE, yVolumes[2])
    btnSfxDec = GUI.addButton("Effets -", xpos, yVolumes[3])
    btnSfxInc = GUI.addButton("Effets +", xpos + 80 * SCALE, yVolumes[3])

    local y = yVolumes[3] + btnH + 35
    btnFullscreen = GUI.addButton("Plein écran", xpos, y)
    btnLighting = GUI.addButton(OPTIONS.lighting and "Lumière oui" or "Lumière non", xpos + 80 * SCALE, y)
    btnLighting.hints = "Éclairage d'ambiance en jeu (torches, halos)"

    y = y + btnH + 35
    btnScale3 = GUI.addButton("Echelle 3", xpos, y)
    btnScale4 = GUI.addButton("Echelle 4", xpos + 80 * SCALE, y)

    btnKeyOptions = GUI.addButton("Touches", xpos, y + btnH + 35)

    btnBack = GUI.addButton("Retour", WIDTH * 3 / 4, HEIGHT * 4 / 5, 64 * SCALE)
end

this.update = function(dt)
    if btnBack.clicked then
        OPTIONS.save()
        ScreenManager.setScreen("MENU")
        return
    end

    -- volumes par crans de 10 ; un son d'exemple fait entendre le niveau des effets
    local function stepVolume(key, delta, sample)
        OPTIONS[key] = math.max(0, math.min(100, OPTIONS[key] + delta))
        OPTIONS.applyVolumes()
        if sample then
            Assets.snd_loot:stop()
            Assets.snd_loot:play()
        end
    end
    if btnMasterDec.clicked then
        stepVolume("master", -10, true)
    end
    if btnMasterInc.clicked then
        stepVolume("master", 10, true)
    end
    if btnVolDec.clicked then
        stepVolume("volume", -10)
    end
    if btnVolInc.clicked then
        stepVolume("volume", 10)
    end
    if btnSfxDec.clicked then
        stepVolume("sfx", -10, true)
    end
    if btnSfxInc.clicked then
        stepVolume("sfx", 10, true)
    end

    if btnFullscreen.clicked then
        OPTIONS.fullscreen = not OPTIONS.fullscreen
        OPTIONS.applyValues()
        this.load()
    end

    if btnLighting.clicked then
        OPTIONS.lighting = not OPTIONS.lighting
        this.load()
    end

    if btnScale3.clicked then
        SCALE = 3
        this.load()
    end
    if btnScale4.clicked then
        SCALE = 4
        this.load()
    end

    if btnKeyOptions.clicked then
        ScreenManager.setScreen("KEYS")
    end
end

this.draw = function()
    Background.draw()
    for i, key in ipairs({ "master", "volume", "sfx" }) do
        GUI.drawProgressBar(xpos, yVolumes[i] - 30, SCALE * 140, 20, OPTIONS[key], 100, 0.8, 0.1, 0.1)
    end
end

this.keypressed = function(key)
    if key == "escape" then
        ScreenManager.setScreen("MENU")
    else
        print("optionscreen key: " .. key)
    end
end

return this
