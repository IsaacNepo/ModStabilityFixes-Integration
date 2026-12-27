-- With Content Expansion, the Antlion that was beaten stays as a trader, without a health component. When she leaves (rain,
-- or a hot or cold Thermal Stone), Content Expansion pushes the game's "death" event so that the next summer can bring
-- another one. The treasure bags of Beneath the World Below listen to it and read the health of whoever died, so the
-- server crashed (bwb_treasurebag.lua, "attempt to index field 'health'").
-- While an Antlion without health pushes "death", that listener is set aside. She already gave her loot when she was beaten.
local G = GLOBAL
local FIX = "guard_antlion_leaves"
local CE, BWB = "3796700387", "3360553731"
local ANTLION, BAGS = "antlion", "scripts/mains/postinit/prefabs/bwb_treasurebag.lua"

local function FromBags(fn)
    return MSF.FromFile(fn, BWB, BAGS)
end

-- Another mod may have wrapped the listener, so look inside too.
local function BagListeners(inst)
    local death, found = inst.event_listeners and inst.event_listeners.death, {}
    for _, fn in ipairs(death and death[inst] or {}) do
        if MSF.FindWrapped(fn, FromBags) then
            table.insert(found, fn)
        end
    end
    return found
end

MSF.Install(FIX, MSF.GetMod(CE) and MSF.GetMod(BWB), function()
    if G.TUNING.BWB_DYNAMICBOSS == false then
        return "the treasure bags of Beneath the World Below are off"
    end
    MSF.ExpectPrefab(FIX, ANTLION)
    AddPrefabPostInit(ANTLION, function(inst)
        if not G.TheWorld.ismastersim then
            return
        end
        local push = inst.PushEvent
        inst.PushEvent = function(self, event, ...)
            if self ~= inst or event ~= "death" or inst.components.health ~= nil then
                return push(self, event, ...)
            end
            local aside = BagListeners(inst)
            for _, fn in ipairs(aside) do
                inst:RemoveEventCallback("death", fn)
                MSF.Report(FIX, MSF.ACTIVE, "a beaten Antlion left")
            end
            local ok, result = G.pcall(push, self, event, ...)
            if inst:IsValid() then
                for _, fn in ipairs(aside) do
                    inst:ListenForEvent("death", fn)
                end
            end
            if not ok then
                G.error(result, 0)
            end
            return result
        end
        -- Beneath the World Below starts listening after this function.
        inst:DoTaskInTime(0, function()
            if #BagListeners(inst) == 0 then
                local bags = G.TUNING.BWB_TREASUREBAG_BOSSES
                MSF.NotFound(FIX, bags ~= nil and bags[ANTLION] == nil, "Beneath the World Below's treasure bag of the Antlion")
            end
        end)
    end)
end)
