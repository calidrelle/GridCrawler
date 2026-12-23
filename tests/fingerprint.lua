-- Empreinte texte d'une carte et de ses objets, pour les tests de référence
-- (tests/test_snapshots.lua) : plan des tuiles, spawn, sortie, or, et chaque
-- objet avec sa position, son niveau, ses pv et son butin. Lisible dans un diff.
local Fingerprint = {}

local function tileChar(type)
    -- WALL / FLOOR / CORRIDOR : globales définies par engine/tile.lua
    if type == WALL then
        return "#"
    elseif type == FLOOR then
        return "."
    elseif type == CORRIDOR then
        return ","
    end
    return "?"
end

local function num(v)
    return string.format("%g", v)
end

local function pos(p)
    return p and (p.x .. "," .. p.y) or "-"
end

function Fingerprint.map(map)
    local lines = {}
    local function add(s)
        lines[#lines + 1] = s
    end

    add("taille " .. map.width .. "x" .. map.height)
    add("spawn " .. pos(map.spawn) .. "  sortie " .. pos(map.grid) .. "  or total " .. tostring(map.totalGolds))
    add("tuiles (# mur, . sol, , couloir, ? autre) :")
    for y = 1, map.height do
        local row = {}
        for x = 1, map.width do
            row[x] = tileChar(map[x][y].type)
        end
        add(table.concat(row))
    end

    add("objets :")
    local objects = {}
    for _, item in ipairs(ItemManager.getItems()) do
        if item.x ~= -1 then -- butin encore caché : listé avec son porteur
            local s = string.format("%-12s %6s %6s", item.name, num(item.x), num(item.y))
            if item.pv > 0 then
                s = s .. "  niv " .. item.level .. "  pv " .. num(item.pv)
            end
            if #item.lootTable > 0 then
                local loot = {}
                for _, l in ipairs(item.lootTable) do
                    loot[#loot + 1] = l.name == "gold" and ("or " .. l.amount) or l.name
                end
                s = s .. "  butin : " .. table.concat(loot, ", ")
            end
            objects[#objects + 1] = s
        end
    end
    table.sort(objects)
    for _, s in ipairs(objects) do
        add(s)
    end
    return table.concat(lines, "\n") .. "\n"
end

return Fingerprint
