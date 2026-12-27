-- Every fix whose mods are enabled reports one of three states, and each one gets a line in the log.
-- Only "target not found" also goes to the admins' chat: that fix is not protecting the server.
local G = GLOBAL

MSF = { ACTIVE = "active", NOT_NEEDED = "not needed", MISSING = "target not found" }

-- These work on each player's side, so what they miss stays in the log.
local CLIENT = { guard_sgp_epic = true, guard_brightmace_netvar = true, guard_gauntlet_netvar = true,
    guard_corruption_cloud = true }

local logged, missing, told, checks, versions = {}, {}, {}, {}, {}
local world, hooked

-- Lua 5.1 can collect a function that debug.setupvalue has just stored in a local shared by several functions, and the next
-- call crashes. So keep each one here too, or in the component it was made for: it goes away with its entity.
local kept = {}

function MSF.SetUpvalue(fn, index, value, component)
    local list = kept
    if component ~= nil then
        list = G.rawget(component, "msf_kept") or {}
        G.rawset(component, "msf_kept", list)
    end
    table.insert(list, value)
    return G.debug.setupvalue(fn, index, value)
end

function MSF.Log(text)
    print("[Mod Stability Fixes] " .. text)
end

function MSF.GetMod(id)
    local mod = G.ModManager:GetMod("workshop-" .. id)
    if mod and mod.modinfo then
        versions[id] = tostring(mod.modinfo.name) .. " " .. tostring(mod.modinfo.version)
    end
    return mod
end

-- The game sends system messages to the whole server, so wait for an admin and say each fix once per admin.
local function Tell()
    local new, en, zh = {}, {}, {}
    for _, player in ipairs(G.AllPlayers) do
        if player.Network ~= nil and player.Network:IsServerAdmin() then
            local known = told[player.userid] or {}
            told[player.userid] = known
            for fix in pairs(missing) do
                new[fix] = new[fix] or not known[fix]
                known[fix] = true
            end
        end
    end
    for _, option in ipairs(modinfo.configuration_options) do
        if new[option.name] then
            table.insert(en, option.label_en)
            table.insert(zh, option.label_zh)
        end
    end
    if #en > 0 then
        G.TheNet:SystemMessage("Mod Stability Fixes: these fixes are not working: " .. table.concat(en, "; ")
            .. ". What they protect changed or was wrapped by another mod. Look for an update; the server log has the details.")
        G.TheNet:SystemMessage("模组稳定性修复：以下修复未生效：" .. table.concat(zh, "；")
            .. "。其保护目标已变更，或被其他模组包装。请检查更新，详情见服务器日志。")
        MSF.Log("told an admin in the chat")
    end
end

local function TellIn(seconds)
    world:DoTaskInTime(seconds, function()
        local ok, reason = G.pcall(Tell)
        if not ok then
            MSF.Log("could not write to the chat: " .. tostring(reason))
        end
    end)
end

local function Start()
    local list = { "game " .. tostring(G.rawget(G, "APP_VERSION")), "Mod Stability Fixes " .. tostring(modinfo.version) }
    for _, version in pairs(versions) do
        table.insert(list, version)
    end
    MSF.Log("versions: " .. table.concat(list, ", "))
    for _, check in ipairs(checks) do
        check()
    end
    -- Both shards load the same mods: the caves only write to their own log.
    if G.TheWorld.ismastershard then
        world = G.TheWorld
        world:ListenForEvent("ms_playerjoined", function() TellIn(5) end)
    end
end

function MSF.Report(fix, state, detail)
    local line = fix .. ": " .. state .. (detail and " (" .. tostring(detail) .. ")" or "")
    if logged[line] then
        return
    end
    logged[line] = true
    MSF.Log(line)
    if not hooked then
        hooked = true
        AddSimPostInit(Start)
    end
    if state == MSF.MISSING and not CLIENT[fix] then
        missing[fix] = true
        if world ~= nil then
            TellIn(1)
        end
    end
end

-- For a target that is not as expected: either its defect is gone, or the fix no longer recognises it.
function MSF.NotFound(fix, harmless, what)
    MSF.Report(fix, harmless and MSF.NOT_NEEDED or MSF.MISSING, what .. (harmless and " needs no fix now" or " changed"))
end

-- The prefab must exist once every mod has loaded, or the fix has nothing to act on. "found", if given, receives it.
function MSF.ExpectPrefab(fix, name, found)
    table.insert(checks, function()
        if G.Prefabs[name] == nil then
            MSF.Report(fix, MSF.MISSING, "no prefab " .. name)
        elseif found then
            local ok, reason = G.pcall(found, G.Prefabs[name]) -- an error here would stop the world from loading
            if not ok then
                MSF.Report(fix, MSF.MISSING, reason)
            end
        end
    end)
end

-- "install" returns why the fix is not needed, or nothing once it is in place. It raises an error if its target is gone.
function MSF.Install(fix, present, install)
    if present and GetModConfigData(fix) ~= false then
        local ok, reason = G.pcall(install, present)
        MSF.Report(fix, not ok and MSF.MISSING or reason and MSF.NOT_NEEDED or MSF.ACTIVE, reason)
    end
end
