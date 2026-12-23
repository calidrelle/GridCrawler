-- Éclairage d'ambiance (engine/lighting.lua) : sources de lumière, option, dessin
local T = require("tests.t")
local Fixture = require("tests.fixture")

local function hasLight(lights, item)
    for _, l in ipairs(lights) do
        if l.item == item then
            return true
        end
    end
    return false
end

T.test("le joueur est toujours une source de lumière", function()
    Fixture.buildLevel(2, 2, 5)
    T.ok(hasLight(Lighting.collect(), Player))
end)

T.test("torches, sorts, boss et or posé éclairent ; les autres objets non", function()
    Map = Fixture.mapFromRows({ "##########", "#........#", "##########" })
    Player.setPosition(2 * TILESIZE, TILESIZE)
    local torch = ItemManager.newTorch(3 * TILESIZE, 0)
    local spell = ItemManager.newSpell(4 * TILESIZE, TILESIZE, 0)
    local gold = ItemManager.newGold(5 * TILESIZE, TILESIZE, 3)
    local barrel = ItemManager.newBarrel(6 * TILESIZE, TILESIZE)
    local lights = Lighting.collect()
    T.ok(hasLight(lights, torch), "torche")
    T.ok(hasLight(lights, spell), "sort")
    T.ok(hasLight(lights, gold), "or")
    T.ok(not hasLight(lights, barrel), "tonneau")
end)

T.test("le boss éclaire", function()
    Fixture.buildBossLevel(2, 1)
    Player.setPosition(Boss.x, Boss.y + 3 * TILESIZE)
    T.ok(hasLight(Lighting.collect(), Boss))
end)

T.test("une lumière loin de l'écran, un or caché dans un butin ou ramassé n'éclairent pas", function()
    Map = Fixture.mapFromRows({ "##########", "#........#", "##########" })
    Player.setPosition(2 * TILESIZE, TILESIZE)
    local far = ItemManager.newTorch(200 * TILESIZE, 0)
    local hidden = ItemManager.newGold(-1, -1, 3)
    local picked = ItemManager.newGold(3 * TILESIZE, TILESIZE, 3)
    picked.actif = false
    local lights = Lighting.collect()
    T.ok(not hasLight(lights, far), "torche hors écran")
    T.ok(not hasLight(lights, hidden), "or caché")
    T.ok(not hasLight(lights, picked), "or ramassé")
end)

T.test("chaque type de sort a sa couleur de lumière", function()
    local colors = {}
    for _ = 1, 30 do
        local spell = ItemManager.newSpell(0, 0, 0)
        colors[table.concat(spell.light.color, ",")] = true
    end
    local n = 0
    for _ in pairs(colors) do
        n = n + 1
    end
    T.eq(n, 3)
end)

T.test("les torches vacillent, les autres lumières restent stables", function()
    local torch = ItemManager.newTorch(3 * TILESIZE, 0)
    local gold = ItemManager.newGold(5 * TILESIZE, TILESIZE, 3)
    local seenTorch, seenGold = {}, {}
    for _ = 1, 20 do
        Lighting.update(0.05)
        seenTorch[Lighting.intensity(torch.light, torch.x, torch.y)] = true
        seenGold[Lighting.intensity(gold.light, gold.x, gold.y)] = true
    end
    local nTorch, nGold = 0, 0
    for _ in pairs(seenTorch) do
        nTorch = nTorch + 1
    end
    for _ in pairs(seenGold) do
        nGold = nGold + 1
    end
    T.ok(nTorch > 1, "torche")
    T.eq(nGold, 1, "or")
end)

local function lightingDrawn(screen)
    local canvases = Fixture.spy(love.graphics, "setCanvas")
    screen.draw()
    return #canvases.calls > 0
end

T.test("écran de jeu : l'éclairage est dessiné, sauf si l'option est coupée", function()
    Fixture.buildLevel(2, 2, 5)
    local gameScreen = require("screens.gamescreen")
    gameScreen.load()
    T.ok(lightingDrawn(gameScreen), "option active")
    OPTIONS.lighting = false
    T.ok(not lightingDrawn(gameScreen), "option coupée")
end)

T.test("après l'éclairage, le mode de fusion et la couleur sont rendus au jeu", function()
    Fixture.buildLevel(2, 2, 5)
    require("screens.gamescreen").load()
    require("screens.gamescreen").draw()
    T.eq(love.graphics.getBlendMode(), "alpha")
    T.eq(love.graphics.getCanvas(), nil)
end)

T.test("seuls les murs sans sol autour (au-delà des murs des salles) sont hors de la lumière", function()
    local map = Fixture.mapFromRows({
        "#######",
        "#######",
        "##...##",
        "#######",
        "#######",
    })
    T.ok(Lighting.isOutside(map, 1, 1), "masse de mur")
    T.ok(Lighting.isOutside(map, 1, 3), "masse de mur à côté du mur de la salle")
    T.ok(not Lighting.isOutside(map, 2, 3), "mur qui borde la salle")
    T.ok(not Lighting.isOutside(map, 2, 2), "coin du mur de la salle")
    T.ok(not Lighting.isOutside(map, 3, 3), "sol")
end)

T.test("écran de jeu : la masse de mur près du joueur reste à la lumière ambiante, le sol est éclairé", function()
    local map = Fixture.buildLevel(2, 2, 5)
    -- joueur sur une case de sol qui a une masse de mur à 2 cases
    local spot
    for x = 3, map.width - 3 do
        for y = 3, map.height - 3 do
            if not spot and map[x][y].type == FLOOR and Lighting.isOutside(map, x + 2, y) then
                spot = { x = x, y = y }
            end
        end
    end
    T.notNil(spot, "case de sol près d'une masse de mur")
    Player.setPosition(spot.x * TILESIZE, spot.y * TILESIZE)
    local gameScreen = require("screens.gamescreen")
    gameScreen.load()
    gameScreen.draw()
    local data = Lighting.getCanvas():newImageData()
    local function lightAt(tx, ty) -- lumière reçue au centre de la case, à l'écran
        local sx = ((tx + 0.5) * TILESIZE - Player.x) * SCALE + PIXELLARGE / 2
        local sy = ((ty + 0.5) * TILESIZE - Player.y) * SCALE + HEIGHT / 2
        return data:getPixel(math.floor(sx), math.floor(sy))
    end
    local px, py = math.floor(Player.x / TILESIZE), math.floor(Player.y / TILESIZE)
    local r = lightAt(px, py)
    T.near(r, 1, "sol sous le joueur éclairé", 0.02)
    local found = false
    for dx = -5, 5 do
        for dy = -4, 4 do
            if Lighting.isOutside(Map, px + dx, py + dy) then
                found = true
                local lr, lg, lb = lightAt(px + dx, py + dy)
                T.near(lr, DATA.LIGHT.ambient[1], "masse de mur " .. dx .. "," .. dy, 0.01)
                T.near(lb, DATA.LIGHT.ambient[3], "masse de mur " .. dx .. "," .. dy, 0.01)
            end
        end
    end
    T.ok(found, "une masse de mur à l'écran")
end)
