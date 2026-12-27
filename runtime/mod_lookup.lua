-- The game asks ModManager:GetMod for every enabled mod each time it creates an entity and each time it adds a component.
-- GetMod reads the list from the start, so with 100 mods each of those takes thousands of comparisons. In a world with 58
-- mods, this was about a third of the Lua work in the host's game.
-- Remember the place of each mod in the list, and check it at every use: the answer is the same.
local G = GLOBAL
local FIX = "guard_mod_lookup"

-- If the game keeps its mods in another way one day, there is nothing to speed up here, and nothing to warn about.
local manager = G.ModManager
MSF.Install(FIX, type(manager.mods) == "table", function()
    local search, place = manager.GetMod, {}
    manager.GetMod = function(self, name, ...)
        local mods = self.mods
        local mod = mods[place[name] or 0]
        if mod ~= nil and mod.modname == name then
            return mod
        end
        mod = search(self, name, ...)
        if mod ~= nil then
            for i, candidate in ipairs(mods) do
                if candidate == mod then
                    place[name] = i
                    break
                end
            end
        end
        return mod
    end
end)
