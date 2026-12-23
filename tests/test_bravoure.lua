-- Actes de bravoure : statuts, compteurs, sauvegarde
local T = require("tests.t")

T.test("lost seulement depuis NA, reset seulement depuis LOST", function()
    local acte = Bravoure.Harpagon
    acte.lost()
    T.eq(acte.status, ACTE_LOST)
    acte.reset()
    T.eq(acte.status, ACTE_NA)
    acte.reset()
    T.eq(acte.status, ACTE_NA, "reset sans effet depuis NA")
end)

T.test("un acte gagné ne se perd plus et garde sa date", function()
    local acte = Bravoure.Harpagon
    acte.achived()
    T.eq(acte.status, ACTE_WIN)
    T.ok(acte.dateRealisation ~= "", "date de réalisation posée")
    local date = acte.dateRealisation
    acte.lost()
    acte.reset()
    acte.achived()
    T.eq(acte.status, ACTE_WIN)
    T.eq(acte.dateRealisation, date)
end)

T.test("Savonnette : remis à NA à chaque nouveau niveau s'il était perdu", function()
    Bravoure.Savonnette.lost()
    Bravoure.resetLevel()
    T.eq(Bravoure.Savonnette.status, ACTE_NA)
end)

T.test("acte à compteur : gagné en atteignant le seuil", function()
    local acte = Bravoure.kill100slimes
    T.eq(acte.countToReach, 100)
    acte.increment(99)
    T.eq(acte.status, ACTE_NA)
    acte.increment()
    T.eq(acte.counter, 100)
    T.eq(acte.status, ACTE_WIN)
end)

T.test("les 5 actes « tuer 100 monstres » ont chacun leur seuil de 100", function()
    for _, name in ipairs({ "kill100slimes", "kill100goblins", "kill100zombies", "kill100vampires", "kill100squelettes" }) do
        local acte = Bravoure[name]
        acte.increment(99)
        T.eq(acte.status, ACTE_NA, name .. " à 99")
        acte.increment()
        T.eq(acte.status, ACTE_WIN, name .. " à 100")
    end
end)

T.test("20 actes sauvegardés, les 3 notifications de clé ne le sont pas", function()
    local saved = 0
    for _, acte in ipairs(Bravoure.getActes()) do
        if acte.toSave then
            saved = saved + 1
        end
    end
    T.eq(saved, 20)
    T.eq(Bravoure.Clef1.toSave, false)
    T.eq(Bravoure.Clef2.toSave, false)
    T.eq(Bravoure.Clef3.toSave, false)
end)

T.test("sauvegarde puis rechargement : statut, compteur et date relus", function()
    Bravoure.Harpagon.achived()
    Bravoure.kill100goblins.increment(42)
    local date = Bravoure.Harpagon.dateRealisation
    Bravoure.save()

    Bravoure.Harpagon.status = ACTE_NA
    Bravoure.Harpagon.dateRealisation = ""
    Bravoure.kill100goblins.counter = 0
    Bravoure.load()

    T.eq(Bravoure.Harpagon.status, ACTE_WIN)
    T.eq(Bravoure.Harpagon.dateRealisation, date)
    T.eq(Bravoure.kill100goblins.counter, 42)
    for _, v in ipairs(table.load("bravoure.sav.txt")) do
        T.ok(v.name:sub(1, 4) ~= "Clef", "pas de clé dans la sauvegarde : " .. v.name)
    end
end)
