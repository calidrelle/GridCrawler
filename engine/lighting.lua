-- Éclairage d'ambiance de l'écran de jeu (option OPTIONS.lighting) : la scène est
-- légèrement assombrie et teintée (DATA.LIGHT.ambient), et des halos de lumière
-- chaude entourent le joueur, les torches, les sorts, le boss et l'or posé.
-- Pour l'ambiance, pas pour la difficulté : le terrain reste bien visible.
-- Seuls l'intérieur des salles, les couloirs et les murs qui les bordent reçoivent la
-- lumière : la masse de mur au-delà (cases « extérieures ») reste à la lumière ambiante.
--
-- Principe (calque de lumière) : on remplit un Canvas de la couleur ambiante, on y
-- ajoute un dégradé radial par source de lumière (fusion additive), puis on pose
-- ce calque sur la scène en fusion multiplicative. Une seconde passe additive très
-- légère fait briller les abords des petites lumières (champ glow de la source).
-- Une source de lumière = un objet avec un champ item.light (table de DATA.LIGHT :
-- radius, color, intensity ; flicker, glow et glowRadius facultatifs).
Lighting = {}

local HALO_SIZE = 128
local halo -- dégradé radial blanc, alpha décroissant du centre au bord
local canvas
local time = 0
local outsideCache = setmetatable({}, { __mode = "k" }) -- carte -> cases extérieures

local function getHalo()
    if not halo then
        local data = love.image.newImageData(HALO_SIZE, HALO_SIZE)
        local r = HALO_SIZE / 2
        data:mapPixel(function(x, y)
            local d = math.dist(x + 0.5, y + 0.5, r, r) / r
            local a = math.max(0, 1 - d)
            return 1, 1, 1, a * a * (3 - 2 * a) -- smoothstep : bord très progressif
        end)
        halo = love.graphics.newImage(data)
        halo:setFilter("linear", "linear")
    end
    return halo
end

local function getCanvas()
    local w, h = love.graphics.getDimensions()
    if not canvas or canvas:getWidth() ~= w or canvas:getHeight() ~= h then
        canvas = love.graphics.newCanvas(w, h)
        canvas:setFilter("linear", "linear")
    end
    return canvas
end

Lighting.getCanvas = function()
    return canvas
end

-- Case extérieure : un mur (ou hors de la carte) sans sol ni couloir parmi ses 8 voisines
Lighting.isOutside = function(map, x, y)
    local tile = map[x] and map[x][y]
    if not tile then
        return true
    end
    if tile.type ~= WALL then
        return false
    end
    for dx = -1, 1 do
        for dy = -1, 1 do
            local t = map[x + dx] and map[x + dx][y + dy]
            if t and t.type ~= WALL then
                return false
            end
        end
    end
    return true
end

local function isOutsideCached(map, x, y)
    local cache = outsideCache[map]
    if not cache then
        cache = {}
        outsideCache[map] = cache
    end
    local key = y * 10000 + x
    local v = cache[key]
    if v == nil then
        v = Lighting.isOutside(map, x, y)
        cache[key] = v
    end
    return v
end

-- Remplit (dans le repère du monde) les cases extérieures visibles à l'écran
local function fillOutside()
    if not Map then
        return
    end
    local px, py = Player.getCenter()
    local halfW = math.ceil(PIXELLARGE / SCALE / 2 / TILESIZE) + 2
    local halfH = math.ceil(HEIGHT / SCALE / 2 / TILESIZE) + 2
    local cx, cy = math.floor(px / TILESIZE), math.floor(py / TILESIZE)
    for x = cx - halfW, cx + halfW do
        for y = cy - halfH, cy + halfH do
            if isOutsideCached(Map, x, y) then
                love.graphics.rectangle("fill", x * TILESIZE, y * TILESIZE, TILESIZE, TILESIZE)
            end
        end
    end
end

Lighting.update = function(dt)
    time = time + dt
end

-- Intensité d'une lumière à cet instant : les lumières avec flicker vacillent
-- doucement, chacune à son rythme (bruit lissé, phase tirée de la position)
Lighting.intensity = function(light, x, y)
    if not light.flicker then
        return light.intensity
    end
    local n = love.math.noise(time * 4, x * 0.37 + y * 0.71)
    return light.intensity * (1 - light.flicker * n)
end

-- Sources de lumière visibles à l'écran (ou assez proches pour que leur halo y entre)
Lighting.collect = function()
    local lights = {}
    local px, py = Player.getCenter()
    local halfW = PIXELLARGE / SCALE / 2
    local halfH = HEIGHT / SCALE / 2
    local function add(item, light, x, y)
        if math.abs(x - px) < halfW + light.radius and math.abs(y - py) < halfH + light.radius then
            table.insert(lights, { item = item, light = light, x = x, y = y })
        end
    end
    add(Player, DATA.LIGHT.player, px, py)
    for _, item in ipairs(ItemManager.getItems()) do
        if item.light and item.actif and item.x > -1 then
            local x, y = item.getCenter()
            add(item, item.light, x, y)
        end
    end
    return lights
end

-- glow faux : halos du calque de lumière ; vrai : lueur des sources qui en ont une
local function drawHalos(lights, glow)
    local img = getHalo()
    for _, l in ipairs(lights) do
        local factor = glow and (l.light.glow or 0) or 1
        if factor > 0 then
            local c = l.light.color
            local k = Lighting.intensity(l.light, l.x, l.y) * factor
            love.graphics.setColor(c[1] * k, c[2] * k, c[3] * k, 1)
            local radius = glow and l.light.glowRadius or l.light.radius
            local s = radius * 2 / HALO_SIZE
            love.graphics.draw(img, l.x, l.y, 0, s, s, HALO_SIZE / 2, HALO_SIZE / 2)
        end
    end
end

-- À appeler dans le repère du monde (après love.graphics.scale/translate et le
-- tremblement de caméra), une fois la scène dessinée et avant le HUD
Lighting.draw = function()
    if not OPTIONS.lighting then
        return
    end
    local lights = Lighting.collect()
    local ambient = DATA.LIGHT.ambient

    -- calque de lumière, dessiné avec la transformation courante du monde
    love.graphics.setCanvas(getCanvas())
    love.graphics.clear(ambient[1], ambient[2], ambient[3], 1)
    love.graphics.setBlendMode("add")
    drawHalos(lights, false)
    -- les cases extérieures ne reçoivent pas de lumière
    love.graphics.setBlendMode("alpha")
    love.graphics.setColor(ambient[1], ambient[2], ambient[3], 1)
    fillOutside()
    love.graphics.setCanvas()

    -- posé sur la scène : chaque pixel multiplié par la lumière reçue
    love.graphics.push()
    love.graphics.origin()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setBlendMode("multiply", "premultiplied")
    love.graphics.draw(canvas)
    love.graphics.pop()

    -- lueur légère par-dessus, sauf sur les cases extérieures (masque au stencil)
    love.graphics.stencil(fillOutside, "replace", 1)
    love.graphics.setStencilTest("equal", 0)
    love.graphics.setBlendMode("add")
    drawHalos(lights, true)
    love.graphics.setStencilTest()

    love.graphics.setBlendMode("alpha")
    love.graphics.setColor(1, 1, 1, 1)
end

return Lighting
