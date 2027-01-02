-- While a player holds Content Expansion's laboratory locator, it looks for the laboratory again at every tick, among every
-- entity of the world. With 25,000 entities that took 15 of the 33 ms that the server has for a tick when the laboratory no
-- longer exists, and about 5 when it does.
-- Content Expansion gives each laboratory's marker a tag with its name: ask the engine for that tag.
-- Content Expansion does the same since 1.0.1.21, and then there is nothing to fix.
-- When the markers do not have such tags, Content Expansion's own search still runs, but only every few seconds.
local G = GLOBAL
local FIX = "guard_ce_locator"
local CE, FILE = "3796700387", "scripts/prefabs/ce_wagstaff_lab_systems.lua"
local LOCATOR, SEARCH, MARKER = "ce_lab_locator", "FindLabMarker", "ce_wagstaff_lab_marker"
local WAIT = 5

local function Upvalue(fn, name)
    local i = 1
    while true do
        local key, value = G.debug.getupvalue(fn, i)
        if key == nil or key == name then
            return value
        end
        i = i + 1
    end
end

-- Does that search go through every entity? Ask it with no world around, so it is safe while the mods load.
local function WalksTheWorld(search)
    local env, walks = G.getfenv(search), false
    local engine = G.setmetatable({}, { __index = function() return function() end end })
    G.setfenv(search, G.setmetatable({}, { __index = function(_, key)
        if key == "Ents" then
            walks = true
            return {}
        end
        return key == "TheSim" and engine or env[key]
    end }))
    local ok = G.pcall(search, "rocky")
    G.setfenv(search, env)
    return walks or not ok
end

MSF.Install(FIX, MSF.GetMod(CE), function()
    local prefab = G.rawget(G.Prefabs, LOCATOR)
    local slot
    local target = MSF.FindWrapped(prefab and prefab.fn, function(fn)
        if MSF.FromFile(fn, CE, FILE) then
            local i = 1
            while true do
                local key = G.debug.getupvalue(fn, i)
                if key == nil then
                    return false
                elseif key == SEARCH then
                    slot = i
                    return true
                end
                i = i + 1
            end
        end
    end)
    G.assert(target, "Content Expansion's laboratory locator changed")
    local _, today = G.debug.getupvalue(target, slot)
    if MSF.FromFile(today, CE, FILE) and not WalksTheWorld(today) then
        return "Content Expansion already asks for the laboratory's tag"
    end

    -- When the first locator appears, so that a mod that already shares the search keeps its own.
    -- "Any": Content Expansion registers its prefabs while it loads, so the game never runs an AddPrefabPostInit of a later mod.
    local done = false
    AddPrefabPostInitAny(function(inst)
        if done or inst.prefab ~= LOCATOR or not G.TheWorld.ismastersim then
            return
        end
        done = true
        local _, search = G.debug.getupvalue(target, slot)
        if not MSF.FromFile(search, CE, FILE) then
            MSF.Report(FIX, MSF.NOT_NEEDED, "another mod already replaces that search")
            return
        end
        local found, again = {}, {}
        local same_marker = Upvalue(search, "LAB_TAG") == MARKER
        MSF.SetUpvalue(target, slot, function(id, ...)
            local marker = G.TheSim:FindFirstEntityWithTag(MARKER .. "_" .. G.tostring(id))
            if marker ~= nil and marker.ce_lab_id == id then
                return marker
            end
            if same_marker then
                -- Its search asks for this tag, so without any marker, or with markers named as expected, it finds nothing.
                local any = G.TheSim:FindFirstEntityWithTag(MARKER)
                if any == nil or any.ce_lab_id ~= nil and any:HasTag(MARKER .. "_" .. G.tostring(any.ce_lab_id)) then
                    return nil
                end
            end
            local key, now = G.tostring(id), G.GetTime()
            marker = found[key]
            if marker ~= nil and marker:IsValid() and marker.ce_lab_id == id then
                return marker
            end
            found[key] = nil
            if now >= (again[key] or 0) then
                found[key] = search(id, ...)
                again[key] = found[key] == nil and now + WAIT or nil
            end
            return found[key]
        end)
    end)
end)
