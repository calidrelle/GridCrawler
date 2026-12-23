-- Auras (effets de statut) : durée, rafraîchissement, effets, acte Martyr
local T = require("tests.t")

local function hasAura(name)
    local n = 0
    for _, a in ipairs(Player.auras) do
        if a == name then
            n = n + 1
        end
    end
    return n
end

T.test("Poison : régénération d'endurance réduite pendant la durée, puis rétablie", function()
    AurasManager.addAura("Poison", 5, Player)
    AurasManager.update(0.5)
    T.eq(Player.regenStamina, 2)
    AurasManager.update(5)
    T.eq(hasAura("Poison"), 0, "aura terminée")
    T.eq(Player.regenStamina, 25)
end)

T.test("Morsure : régénération de vie réduite pendant la durée, puis rétablie", function()
    AurasManager.addAura("Morsure", 3, Player)
    AurasManager.update(0.5)
    T.eq(Player.regenPv, 0.1)
    AurasManager.update(3)
    T.eq(Player.regenPv, 0.5)
end)

T.test("une aura déjà active est rafraîchie, pas empilée", function()
    AurasManager.addAura("Poison", 5, Player)
    AurasManager.update(4)
    AurasManager.addAura("Poison", 5, Player) -- durée remise à 5
    T.eq(hasAura("Poison"), 1, "une seule occurrence")
    AurasManager.update(4.5)
    T.eq(hasAura("Poison"), 1, "toujours active 8,5 s après la première")
    AurasManager.update(1)
    T.eq(hasAura("Poison"), 0)
end)

T.test("Saignement : 1,5 dégât par seconde, avec le ratio de difficulté", function()
    OPTIONS.DIFFICULTY = 2
    Player.pv = 10
    AurasManager.addAura("Saignement", 3.5, Player)
    for _ = 1, 14 do
        AurasManager.update(0.25) -- coups à 1 s, 2 s et 3 s
    end
    T.eq(hasAura("Saignement"), 0)
    T.near(Player.pv, 10 - 3 * 1.5 * DATA.RATIO_NORMAL)
end)

T.test("trois auras différentes en même temps : acte Martyr", function()
    AurasManager.addAura("Poison", 5, Player)
    AurasManager.addAura("Morsure", 5, Player)
    T.eq(Bravoure.Martyr.status, ACTE_NA)
    AurasManager.addAura("Saignement", 5, Player)
    T.eq(Bravoure.Martyr.status, ACTE_WIN)
end)

T.test("recevoir une aura fait perdre l'acte correspondant", function()
    AurasManager.addAura("Poison", 5, Player)
    AurasManager.addAura("Morsure", 5, Player)
    AurasManager.addAura("Saignement", 5, Player)
    T.eq(Bravoure.Vaccine.status, ACTE_LOST)
    T.eq(Bravoure.GousseDAil.status, ACTE_LOST)
    T.eq(Bravoure.Sparadrap.status, ACTE_LOST)
end)

T.test("une aura inconnue est refusée", function()
    T.raises(function()
        AurasManager.addAura("Brûlure", 5, Player)
    end)
end)
