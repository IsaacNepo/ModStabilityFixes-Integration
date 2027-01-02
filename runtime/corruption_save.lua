-- The Lunar Corruption 1.32 renamed its world component, from "corruption" to "the_lunar_corruption". The game hands saved data
-- to a component by its name, so the progress of a world saved by 1.31 or older was dropped when it opened, and lost for good at
-- the next save: a corruption that had been defeated came back, and its phase, mass and one-time events started over.
-- Give the old entry to the new component, once: after that the world has an entry under the new name.
-- The same version also loads a number into the flag that says "a Lunar Infuser is being placed now" (a misplaced line in its
-- OnLoad). A number counts as true, so no Lunar Infuser came in a world that had been reopened.
local G = GLOBAL
local FIX = "guard_corruption_save"
local OLD, NEW = "corruption", "the_lunar_corruption"

local function Component(name)
    local ok, class = G.pcall(G.require, "components/" .. name)
    return ok and type(class) == "table" and type(class.SpawnExpandingRift) == "function" and class or nil
end

-- The game has a component called "corruption" too (the King's Cane), with other fields.
local function IsProgress(entry)
    return type(entry) == "table" and type(entry.mass) == "number" and type(entry.phase) == "number"
end

MSF.Install(FIX, MSF.GetMod("3738419726"), function()
    local class = Component(NEW)
    if class == nil and Component(OLD) ~= nil then
        return "this version still uses the old name"
    end
    G.assert(class ~= nil and type(class.OnLoad) == "function", "The Lunar Corruption's component changed")
    AddComponentPostInit(NEW, function(component, inst)
        if not G.TheWorld.ismastersim or inst ~= G.TheWorld then
            return
        end
        -- It looks for one already in the world with ipairs(Ents), which finds nothing: each full moon would bring another.
        local has = component.HasLunarInfuser
        component.HasLunarInfuser = function(self, ...)
            if has(self, ...) then
                return true
            end
            for _, ent in pairs(G.Ents) do
                if ent.prefab == "lunar_infuser" and ent:IsValid() then
                    return true
                end
            end
            return false
        end
        -- "One came in this full moon" is saved and was never cleared: a world had one Lunar Infuser in its whole life.
        inst:WatchWorldState("isfullmoon", function(_, full)
            if not full then
                component.lunar_infuser_spawned_this_full_moon = false
            end
        end)
        local load = component.OnLoad
        component.OnLoad = function(self, ...)
            load(self, ...)
            if type(self._spawning_lunar_infuser) == "number" then
                self._spawning_lunar_infuser = false
            end
        end
        local set = inst.SetPersistData
        inst.SetPersistData = function(self, data, ...)
            if type(data) == "table" and data[NEW] == nil and IsProgress(data[OLD]) then
                data[NEW] = data[OLD]
                MSF.Log(FIX .. ": progress of the corruption kept (phase " .. data[OLD].phase .. ", mass " .. data[OLD].mass
                    .. (data[OLD].corruption_defeated and ", defeated)" or ")"))
            end
            -- The same flag, saved as true in an earlier full moon without this guard: it would cost the world the next one.
            local entry, state = type(data) == "table" and data[NEW], type(data) == "table" and data.worldstate
            if type(entry) == "table" and type(state) == "table" and state.isfullmoon == false then
                entry.lunar_infuser_spawned_this_full_moon = false
            end
            return set(self, data, ...)
        end
    end)
end)
