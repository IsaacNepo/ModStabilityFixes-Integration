-- Island Adventures' Bioluminescence comes from an invisible spawner in the sea, which keeps its lights in
-- inst.children, as a list. That field belongs to the game: it holds the entities attached to another one, each as a
-- key, and EntityScript:Remove goes through the keys to remove them too. With one light left, the first key was the
-- number 1, and whatever removed the spawner crashed the server (entityscript.lua, "attempt to index local 'k'").
-- The Winterlands' ice removes it when the sea freezes under it, for example around a player with the Chillest Amulet.
local G = GLOBAL
local FIX = "guard_ia_bioluminescence"
local IA = "1467214795"
local SPAWNER = "bioluminescence_spawner"

MSF.Install(FIX, MSF.GetMod(IA), function()
    MSF.ExpectPrefab(FIX, SPAWNER)
    AddPrefabPostInit(SPAWNER, function(inst)
        if inst.children == nil then
            MSF.NotFound(FIX, true, "Island Adventures' " .. SPAWNER)
        end
        -- Remove tells the listeners first and reads the field afterwards. What is not an entity leaves it here, and the
        -- lights stay in the sea: only the ones on the ice go away, as The Winterlands does with them.
        inst:ListenForEvent("onremove", function()
            for key in pairs(inst.children or {}) do
                if type(key) ~= "table" then
                    inst.children[key] = nil
                    MSF.Report(FIX, MSF.ACTIVE, "removed a " .. SPAWNER .. " that still had lights")
                end
            end
        end)
    end)
end)
