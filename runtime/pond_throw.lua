-- Heavy, But Throwable and Pond OceanTree ship the same component file, and Pond OceanTree's copy is the one that
-- loads. Its ThrowAt reads item.components.submersible without a nil check, so throwing a heavy item that cannot
-- sink crashes the server.
-- The throw first runs as written. Only if it fails for such an item, and because of the missing component, it runs
-- again on the item already dropped, with a stand-in for the component that is gone right after. Up to the failing
-- line, Pond OceanTree's own code only sets values, so running it twice is the same as once. That is not so for a
-- wrapper from a third mod: it runs twice too.
-- Code that checks for the component succeeds at first and never sees the stand-in.
local G = GLOBAL
local FIX = "guard_pond_throw"
local MARK = "compat_guarded_pond_throw" -- shared with other compatibility mods that carry this guard
local HBT, POND = "3435607934", "3675508496"

local function Nothing() end

-- The component's own methods do nothing. Any other name is nil, so a field that is only read never counts as true.
local STAND_IN = { __index = function(_, key)
    return type(G.require("components/submersible")[key]) == "function" and Nothing or nil
end }

-- The error names the component or, if the author keeps it in a local first, is about a nil value in that file. Any
-- other error belongs to someone else, and repeating the throw would only do things twice.
local function MissingSubmersible(err)
    return type(err) == "string" and (err:find("submersible", 1, true) ~= nil
        or err:find("heavythrower.lua:", 1, true) ~= nil and err:find("nil value", 1, true) ~= nil)
end

MSF.Install(FIX, MSF.GetMod(HBT) and MSF.GetMod(POND), function()
    local class = G.require("components/heavythrower")
    if G.rawget(class, MARK) then
        return "already protected by another mod"
    end
    local throw = class.ThrowAt
    if not MSF.FindWrapped(throw, function(fn) return MSF.FromMod(fn, POND) end) then
        G.assert(MSF.FindWrapped(throw, function(fn) return MSF.FromMod(fn, HBT) end), "ThrowAt is not Pond OceanTree's")
        return "Heavy, But Throwable's own ThrowAt is in use"
    end

    G.rawset(class, MARK, true)
    class.ThrowAt = function(self, pt, thrown, ...)
        local inventory = self.inst.components.inventory
        if inventory == nil or type(thrown) ~= "table" or thrown.components.submersible ~= nil then
            return throw(self, pt, thrown, ...)
        end
        local drop, previous, item = inventory.DropItem, G.rawget(inventory, "DropItem"), nil
        -- Runs the throw with "take" as the inventory's DropItem, for one call.
        local function Try(take, ...)
            inventory.DropItem = function(...)
                inventory.DropItem = previous
                return take(...)
            end
            local ok, done, cause = G.pcall(throw, self, pt, thrown, ...)
            inventory.DropItem = previous
            return ok, done, cause
        end
        local ok, done, cause = Try(function(...)
            item = drop(...)
            return item
        end, ...)
        local bare = item ~= nil and item.components.submersible == nil
        if ok then
            if done and bare and item.Physics ~= nil and item:IsValid() then
                MSF.Report(FIX, MSF.NOT_NEEDED, "Pond OceanTree already handles items that cannot sink")
            end
            return done, cause
        elseif bare and MissingSubmersible(done) then
            local failure, standin = done, G.setmetatable({ force_no_repositioning = false }, STAND_IN)
            item.components.submersible = standin
            ok, done, cause = Try(function() return item end, ...)
            if item.components.submersible == standin then
                item.components.submersible = nil
            end
            if ok then
                MSF.Report(FIX, MSF.ACTIVE, "protected a throw of " .. tostring(item.prefab))
                return done, cause
            end
            -- What stops the throw now is not the missing component, so that error is the one to show.
            MSF.Log("the throw of " .. tostring(item.prefab) .. " failed again with " .. FIX .. " on; first error: " .. failure)
        end
        G.error(done, 0)
    end
end)
