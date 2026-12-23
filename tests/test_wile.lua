-- Utilitaires globaux : wile.lua et fonctions math de main.lua
local T = require("tests.t")

T.test("display2decimale / display1decimale tronquent (sans arrondir)", function()
    T.eq(wile.display2decimale(3.14159), 3.14)
    T.eq(wile.display2decimale(2.999), 2.99)
    T.eq(wile.display1decimale(2.99), 2.9)
end)

T.test("boolToStr et nvl", function()
    T.eq(wile.boolToStr(true), "true")
    T.eq(wile.boolToStr(false), "false")
    T.eq(wile.boolToStr(nil), "nil")
    T.eq(wile.nvl(nil), "")
    T.eq(wile.nvl(5), 5)
end)

T.test("trim retire les espaces au début et à la fin", function()
    T.eq(trim("  a b  "), "a b")
    T.eq(trim(""), "")
end)

T.test("table.contains, removeFromValue, removeAll", function()
    local t = { "a", "b", "c", "b" }
    T.ok(table.contains(t, "c"))
    T.ok(not table.contains(t, "z"))
    T.ok(table.removeFromValue(t, "b"), "removeFromValue renvoie vrai")
    T.eq(#t, 3, "une seule occurrence retirée (la dernière)")
    T.eq(t[2], "b")
    T.ok(not table.removeFromValue(t, "z"))
    table.removeAll(t)
    T.eq(#t, 0)
end)

T.test("table.save puis table.load redonnent la même table", function()
    local original = {
        nom = "Acte \"test\"\nsur deux lignes",
        nombre = 12.5,
        actif = true,
        inactif = false,
        liste = { 1, 2, { profond = "oui" } },
    }
    table.save(original, "test_serialize.txt")
    local relu = table.load("test_serialize.txt")
    love.filesystem.remove("test_serialize.txt")
    T.eq(relu.nom, original.nom)
    T.eq(relu.nombre, 12.5)
    T.eq(relu.actif, true)
    T.eq(relu.inactif, false)
    T.eq(#relu.liste, 3)
    T.eq(relu.liste[2], 2)
    T.eq(relu.liste[3].profond, "oui")
end)

T.test("table.load d'un fichier absent renvoie une table vide", function()
    local t = table.load("fichier_absent.txt")
    T.eq(type(t), "table")
    T.eq(next(t), nil)
end)

T.test("math.dist, math.sign, math.impair", function()
    T.eq(math.dist(0, 0, 3, 4), 5)
    T.eq(math.sign(-3), -1)
    T.eq(math.sign(0), 0)
    T.eq(math.sign(7), 1)
    -- impair(x) : plus grand impair strictement inférieur à x arrondi au pair inférieur
    T.eq(math.impair(6), 5)
    T.eq(math.impair(7), 5)
    T.eq(math.impair(12), 11)
end)
