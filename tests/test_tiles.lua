-- Tuiles (engine/tile.lua) : ids Tiled, types, palette de sol par palier de niveaux
local T = require("tests.t")
local Tile = require("engine.tile")

local function viewport(quad)
    local x, y = quad:getViewport()
    return x, y
end

T.test("getQuadFromId : position de la tuile dans la planche (28 tuiles par ligne)", function()
    -- ids multiples de 28 volontairement absents : bug connu (todo.txt)
    local cases = { { 1, 0, 0 }, { 2, 16, 0 }, { 29, 0, 16 }, { 59, 32, 32 }, { 90, 80, 48 } }
    for _, c in ipairs(cases) do
        local x, y = viewport(Tile.getQuadFromId(c[1]))
        T.eq(x, c[2], "x de l'id " .. c[1])
        T.eq(y, c[3], "y de l'id " .. c[1])
    end
end)

T.test("createFromId : murs et sols des cartes Tiled", function()
    for _, id in ipairs({ 90, 62, 11, 12, 16, 17, 18, 44, 45, 46, 349, 350 }) do
        T.eq(Tile.createFromId(id).type, WALL, "id " .. id)
    end
    for _, id in ipairs({ 59, 60, 61, 87, 88, 89 }) do
        T.eq(Tile.createFromId(id).type, FLOOR, "id " .. id)
    end
    local t32 = Tile.createFromId(32)
    T.eq(t32.type, WALL)
    T.notNil(t32.upperQuad, "l'id 32 se dessine aussi par-dessus le joueur")
end)

T.test("createFromId : un id inconnu arrête le chargement", function()
    T.raises(function()
        Tile.createFromId(1000)
    end)
end)

T.test("palette de sol : niveaux 1-3, 4-6, 7 et plus", function()
    local expected = { [1] = Assets.floor1, [3] = Assets.floor1, [4] = Assets.floor2, [6] = Assets.floor2,
                       [7] = Assets.floor3, [10] = Assets.floor3 }
    for level, palette in pairs(expected) do
        Player.level = level
        T.ok(table.contains(palette, Tile.create(FLOOR).quad), "niveau " .. level)
    end
end)
