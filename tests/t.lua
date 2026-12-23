-- Mini bibliothèque de tests : enregistrement des tests et assertions.
-- Un fichier tests/test_*.lua fait :
--     local T = require("tests.t")
--     T.test("ce que vérifie le test", function() T.eq(1 + 1, 2) end)
local T = {}

T.cases = {}
T.currentFile = "?"

function T.test(name, fn)
    table.insert(T.cases, { file = T.currentFile, name = name, fn = fn })
end

local function fmt(v)
    if type(v) == "string" then
        return string.format("%q", v)
    end
    return tostring(v)
end

-- niveau 3 : l'erreur pointe sur la ligne du test, pas sur l'assertion
local function fail(msg, prefix)
    error((prefix and (prefix .. " : ") or "") .. msg, 3)
end

function T.eq(actual, expected, msg)
    if actual ~= expected then
        fail("attendu " .. fmt(expected) .. ", obtenu " .. fmt(actual), msg)
    end
end

function T.near(actual, expected, msg, eps)
    eps = eps or 1e-9
    if type(actual) ~= "number" or math.abs(actual - expected) > eps then
        fail("attendu " .. fmt(expected) .. " (à " .. eps .. " près), obtenu " .. fmt(actual), msg)
    end
end

function T.ok(value, msg)
    if not value then
        fail("condition fausse", msg)
    end
end

function T.isNil(value, msg)
    if value ~= nil then
        fail("attendu nil, obtenu " .. fmt(value), msg)
    end
end

function T.notNil(value, msg)
    if value == nil then
        fail("valeur nil inattendue", msg)
    end
end

function T.raises(fn, msg)
    if pcall(fn) then
        fail("une erreur était attendue", msg)
    end
end

function T.between(value, min, max, msg)
    if type(value) ~= "number" or value < min or value > max then
        fail("attendu entre " .. min .. " et " .. max .. ", obtenu " .. fmt(value), msg)
    end
end

return T
