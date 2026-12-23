-- Some mods call Builder:ActivateCurrentResearchMachine() without the recipe. The game reads recipe.name at a crafting
-- station (Tackle Receptacle, Terra Firma Tamper...), and so do some modded ones, such as The Winterlands' Ursa Major
-- (polarbearking): the server crashes. For those calls only, take the recipe from the function that is crafting.
-- Without one, skip the activation at a crafting station, where the crash is certain, and leave the others as they are.
local G = GLOBAL
local debug = G.debug
local FIX = "guard_research_no_recipe"
local MARK = "compat_guarded_research_no_recipe" -- shared with other compatibility mods that carry this guard
-- Island Adventures - Core, Content Expansion and Desolation Forest make such calls.
local CALLERS = { "3435352667", "3796700387", "2889856048" }

-- Look for "recipe", or for "data.recipe" in an event, among the variables of the function that called the guarded
-- method (level 3). Go a little further up too, past wrappers from other mods.
local function FindRecipe()
    for level = 3, 8 do
        local info = debug.getinfo(level, "Sf")
        if info == nil then
            return nil
        end
        for _, read in ipairs(info.what == "Lua" and { debug.getlocal, debug.getupvalue } or {}) do
            local where, i = read == debug.getlocal and level or info.func, 1
            local name, value = read(where, i)
            while name ~= nil do
                if name == "data" and type(value) == "table" then
                    name, value = "recipe", value.recipe
                end
                if name == "recipe" and type(value) == "table" and value.name ~= nil and G.AllRecipes[value.name] then
                    return value
                end
                i = i + 1
                name, value = read(where, i)
            end
        end
    end
end

MSF.Install(FIX, MSF.AnyMod(CALLERS), function()
    G.assert(type(G.require("components/builder").ActivateCurrentResearchMachine) == "function",
        "the builder has no ActivateCurrentResearchMachine")
    AddComponentPostInit("builder", function(self)
        if G.rawget(self, MARK) then
            MSF.Report(FIX, MSF.NOT_NEEDED, "already protected by another mod")
            return
        end
        local activate = self.ActivateCurrentResearchMachine
        G.rawset(self, MARK, true)
        self.ActivateCurrentResearchMachine = function(self, recipe, ...)
            local station = self.current_prototyper
            if recipe == nil and station ~= nil and station.components.prototyper ~= nil then
                recipe = FindRecipe()
                if recipe ~= nil then
                    MSF.Report(FIX, MSF.ACTIVE, "recovered a missing recipe")
                elseif station.components.craftingstation ~= nil then
                    MSF.Report(FIX, MSF.ACTIVE, "skipped an activation without a recipe")
                    return
                end
            end
            return activate(self, recipe, ...)
        end
    end)
end)
