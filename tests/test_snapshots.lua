-- Tests de référence (« photo » de la génération) : pour quelques graines fixes,
-- l'empreinte du donjon produit (tests/fingerprint.lua) doit rester identique à
-- celle enregistrée dans tests/snapshots/. Un écart signale un changement de la
-- génération : s'il est voulu, relancer avec --update-snapshots pour réécrire
-- les références, et relire le diff des fichiers avant de committer.
local T = require("tests.t")
local Fixture = require("tests.fixture")
local Fingerprint = require("tests.fingerprint")
local TestSession = require("testsession")

local DIR = "tests/snapshots/"

local function lines(s)
    local t = {}
    for line in (s .. "\n"):gmatch("(.-)\n") do
        t[#t + 1] = line
    end
    return t
end

local function check(name, text)
    local path = DIR .. name .. ".txt"
    if TestSession.UPDATE_SNAPSHOTS then
        local f = assert(io.open(love.filesystem.getSource() .. "/" .. path, "w"))
        f:write(text)
        f:close()
        return
    end
    local expected = love.filesystem.read(path)
    if not expected then
        error("référence absente : " .. path .. " (lancer avec --update-snapshots pour la créer)", 2)
    end
    expected = expected:gsub("\r", "")
    if expected == text then
        return
    end
    local e, a = lines(expected), lines(text)
    for i = 1, math.max(#e, #a) do
        if e[i] ~= a[i] then
            error(string.format("%s diffère de la référence à la ligne %d :\n  attendu : %s\n  obtenu  : %s\n" ..
                                    "(changement voulu ? relancer avec --update-snapshots et relire le diff)", path, i,
                tostring(e[i]), tostring(a[i])), 2)
        end
    end
end

local CASES = {
    -- niveau, difficulté, graine
    { 1, 2, 1 }, { 1, 2, 2 }, { 1, 2, 3 },
    { 5, 2, 1 }, { 5, 2, 2 }, { 5, 2, 3 },
    { 9, 2, 1 }, { 9, 2, 2 }, { 9, 2, 3 },
    { 3, 1, 7 }, { 3, 3, 7 },
}

for _, c in ipairs(CASES) do
    local level, difficulty, seed = c[1], c[2], c[3]
    local name = string.format("donjon_niv%d_diff%d_graine%d", level, difficulty, seed)
    T.test(name, function()
        check(name, Fingerprint.map(Fixture.buildLevel(level, difficulty, seed)))
    end)
end

T.test("boss_diff2_graine1", function()
    check("boss_diff2_graine1", Fingerprint.map(Fixture.buildBossLevel(2, 1)))
end)

T.test("boutique", function()
    ItemManager.reset()
    Map = require("engine.dungeonBuilder").buildFromTiled("maps/shop.lua")
    check("boutique", Fingerprint.map(Map))
end)
