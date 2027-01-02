-- The Winterlands turns the sea into ice, by the cold or around a player with the Chillest Amulet. What it does not know in the
-- sea goes through DestroyEntity when the ice forms or breaks: corals, wrecks, empty boats, chests, nets and what they hold.
-- * The amulet's ice destroys nothing that was in the sea.
-- * The natural ice works as its author made it, but spares buildings, boats and whatever holds items.
-- * A land creature on the water when the ice breaks, and prefabs with the author's own OnPolarFreeze, are left to the author.
local G = GLOBAL
local FIX = "guard_winterlands_ice"
local WINTERLANDS, FILE = "3383047161", "scripts/components/polarice_manager.lua"
local SAVED = "msf_amulet_ice" -- in the component's own save data, which ignores fields that it does not know

local function FromManager(fn)
    return MSF.FromFile(fn, WINTERLANDS, FILE)
end

-- The Quacken and its tentacles have a locomotor without paths on water, although they live there.
local function IsLandCreature(ent)
    local locomotor = ent.components.locomotor
    return locomotor ~= nil and not locomotor:CanPathfindOnWater() and not ent:HasTag("kraken")
        and not ent:HasTag("kraken_tentacle")
end

-- The fix acts on the global DestroyEntity: the manager has to call it, and not through a local of its own.
local function CallsDestroyEntity(fn)
    local i = 1
    while true do
        local key = G.debug.getupvalue(fn, i)
        if key == nil then
            break
        elseif key == "DestroyEntity" then
            return false
        end
        i = i + 1
    end
    local ok, code = G.pcall(G.string.dump, fn)
    -- Only Lua 5.1 bytecode keeps the name this way; with any other there is no way to tell.
    return not ok or code:sub(1, 4) ~= "\27Lua" or code:find("DestroyEntity\0", 1, true) ~= nil
end

local function IsBuiltOrHolds(ent)
    local recipe = G.AllRecipes[ent.prefab]
    local container, inventory = ent.components.container, ent.components.inventory
    return ent:HasTag("structure") or ent:HasTag("wall") or ent:HasTag("boat") or ent:HasTag("ia_boat")
        or recipe ~= nil and recipe.placer ~= nil
        or ent.components.locomotor == nil and (container ~= nil and not container:IsEmpty()
            or inventory ~= nil and inventory:NumItems() > 0)
end

local function Protect(self)
    local create, destroy = self.CreateIceAtTile, self.DestroyIceAtTile
    local forming, breaking = MSF.FindWrapped(create, FromManager), MSF.FindWrapped(destroy, FromManager)
    if forming == nil or breaking == nil or not CallsDestroyEntity(forming) or not CallsDestroyEntity(breaking) then
        MSF.NotFound(FIX, false, "The Winterlands' ice manager")
        return
    end
    local map = self.inst.Map
    -- Tiles that the amulet froze, by "x,y". When its time is up, the manager forgets that they were temporary.
    local amulet, by_amulet = {}, false

    local function IsIce(tx, ty)
        return map:GetTile(tx, ty) == G.WORLD_TILES.POLAR_ICE
    end

    local function Key(tx, ty)
        return tx .. "," .. ty
    end

    local function IsSpared(ent)
        -- The manager also reaches what is on the tiles around, so look at the tile of the entity too.
        if by_amulet or amulet[Key(map:GetTileCoordsAtPoint(ent.Transform:GetWorldPosition()))] then
            return not IsLandCreature(ent)
        end
        return IsBuiltOrHolds(ent)
    end

    local said = {}
    local function Follow(fn)
        local env = G.getfenv(fn)
        G.setfenv(fn, G.setmetatable({
            DestroyEntity = function(ent, ...)
                if not IsSpared(ent) then
                    return env.DestroyEntity(ent, ...)
                end
                local ice = by_amulet and "the amulet's ice" or "the ice"
                if not said[ice] then
                    said[ice] = true
                    MSF.Report(FIX, MSF.ACTIVE, ice .. " spared " .. tostring(ent.prefab))
                end
            end,
            -- "removed ent" comes before each removal. For what stays it would be false, and repeated 4 times a second.
            print = function(text, ent, ...)
                if not (type(text) == "string" and text:find("[Polar Ice", 1, true) and type(ent) == "table" and IsSpared(ent)) then
                    env.print(text, ent, ...)
                end
            end,
        }, { __index = env, __newindex = env }))
    end
    Follow(forming)
    Follow(breaking)

    self.CreateIceAtTile = function(manager, tx, ty, duration, ...)
        local before, was_ice = by_amulet, IsIce(tx, ty)
        by_amulet = duration ~= nil -- only the amulet's ice has a duration
        local ok, result = G.pcall(create, manager, tx, ty, duration, ...)
        by_amulet = before
        if duration ~= nil and not was_ice and IsIce(tx, ty) then
            amulet[Key(tx, ty)] = true
        end
        if not ok then
            G.error(result, 0)
        end
        return result
    end

    self.DestroyIceAtTile = function(manager, tx, ty, ...)
        local before, key = by_amulet, Key(tx, ty)
        by_amulet = amulet[key] == true
        local ok, result = G.pcall(destroy, manager, tx, ty, ...)
        by_amulet = before
        if not IsIce(tx, ty) then -- something may have kept the ice in place
            amulet[key] = nil
        end
        if not ok then
            G.error(result, 0)
        end
        return result
    end

    local save, load = self.OnSave, self.OnLoad
    self.OnSave = function(manager, ...)
        local data, refs = save(manager, ...)
        local list = {}
        for key in pairs(amulet) do
            local tx, ty = key:match("^(-?%d+),(-?%d+)$")
            if tx ~= nil and IsIce(G.tonumber(tx), G.tonumber(ty)) then
                table.insert(list, key)
            end
        end
        if type(data) == "table" and #list > 0 then
            data[SAVED] = list
        end
        return data, refs
    end
    self.OnLoad = function(manager, data, ...)
        for _, key in ipairs(data ~= nil and data[SAVED] or {}) do
            amulet[key] = true
        end
        return load(manager, data, ...)
    end
end

MSF.Install(FIX, MSF.GetMod(WINTERLANDS), function()
    MSF.ExpectPrefab(FIX, "frostwalkeramulet")
    AddComponentPostInit("polarice_manager", Protect)
end)
