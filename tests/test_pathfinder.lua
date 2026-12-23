-- Pathfinding A* (engine/pathfinder.lua) sur de petites cartes faites à la main
local T = require("tests.t")
local Fixture = require("tests.fixture")

-- Vérifie qu'un chemin va de (x1, y1) à (x2, y2) en cases voisines, sans mur.
-- path.path est rangé de l'arrivée vers le départ.
local function checkPath(map, path, x1, y1, x2, y2)
    T.notNil(path, "chemin trouvé")
    local nodes = path.path
    T.eq(nodes[1].x, x2, "arrivée x")
    T.eq(nodes[1].y, y2, "arrivée y")
    T.eq(nodes[#nodes].x, x1, "départ x")
    T.eq(nodes[#nodes].y, y1, "départ y")
    for i, node in ipairs(nodes) do
        T.ok(map[node.x][node.y].type ~= WALL, "case " .. node.x .. "," .. node.y .. " libre")
        if i > 1 then
            local p = nodes[i - 1]
            T.ok(math.abs(p.x - node.x) <= 1 and math.abs(p.y - node.y) <= 1, "cases voisines")
        end
    end
end

T.test("couloir droit : chemin direct", function()
    local map = Fixture.mapFromRows({
        "#######",
        "#.....#",
        "#######",
    })
    local path = map.pathfinder.getPath(2, 2, 6, 2)
    checkPath(map, path, 2, 2, 6, 2)
    T.eq(#path.path, 5)
end)

T.test("salle ouverte : les diagonales comptent pour un pas", function()
    local map = Fixture.mapFromRows({
        "#####",
        "#...#",
        "#...#",
        "#...#",
        "#####",
    })
    local path = map.pathfinder.getPath(2, 2, 4, 4)
    checkPath(map, path, 2, 2, 4, 4)
    T.eq(#path.path, 3)
end)

T.test("pas de diagonale le long d'un coin de mur", function()
    local map = Fixture.mapFromRows({
        "#####",
        "#.#.#",
        "#...#",
        "#####",
    })
    local path = map.pathfinder.getPath(2, 2, 3, 3)
    checkPath(map, path, 2, 2, 3, 3)
    T.eq(#path.path, 3, "contourne par (2,3)")
end)

T.test("case enfermée entre deux murs en diagonale : pas de chemin", function()
    local map = Fixture.mapFromRows({
        "#####",
        "#.#.#",
        "##..#",
        "#####",
    })
    T.isNil(map.pathfinder.getPath(2, 2, 3, 3))
end)

T.test("contournement d'un mur", function()
    local map = Fixture.mapFromRows({
        "#########",
        "#...#...#",
        "#...#...#",
        "#.......#",
        "#########",
    })
    local path = map.pathfinder.getPath(2, 2, 8, 2)
    checkPath(map, path, 2, 2, 8, 2)
end)

T.test("zones séparées : pas de chemin", function()
    local map = Fixture.mapFromRows({
        "#######",
        "#..#..#",
        "#..#..#",
        "#######",
    })
    T.isNil(map.pathfinder.getPath(2, 2, 5, 2))
end)

T.test("plusieurs recherches de suite donnent le même chemin", function()
    local map = Fixture.mapFromRows({
        "#########",
        "#...#...#",
        "#...#...#",
        "#.......#",
        "#########",
    })
    local first = map.pathfinder.getPath(2, 2, 8, 2)
    map.pathfinder.getPath(8, 3, 2, 4)
    local again = map.pathfinder.getPath(2, 2, 8, 2)
    T.eq(#again.path, #first.path)
    for i, node in ipairs(first.path) do
        T.eq(again.path[i], node)
    end
end)
