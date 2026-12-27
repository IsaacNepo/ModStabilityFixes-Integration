-- Content Expansion's Ripple Scarf protects its owner from miasma and acid rain while it is in the ornament box. When the
-- box turns it on or off, the scarf sends the owner the game's "itemget" or "itemlose" only to have that protection
-- refreshed, and sends it without data. The game's own listener reads data.slot (components/inventory_replica.lua, or
-- container_replica.lua if the box came out of a chest or backpack), so the server crashed.
-- For an event without data from those two calls, run only the listener it was meant for: Content Expansion's refresh.
local G = GLOBAL
local FIX = "guard_ce_ripplescarf"
local CE = "3796700387"
local SCARF, REFRESH = "ce_ripplescarf", "scripts/prefabs/ripplescarf.lua"
local EVENTS = { EnableOrnamentEffect = "itemget", DisableOrnamentEffect = "itemlose" }

local function Refresh(player, event)
    local listeners, found = player.event_listeners and player.event_listeners[event], false
    for _, fn in ipairs(listeners and listeners[player] or {}) do
        if MSF.FindWrapped(fn, function(f) return MSF.FromFile(f, CE, REFRESH) end) then
            found = true
            fn(player)
        end
    end
    return found
end

local function Deliver(owner, event)
    MSF.Report(FIX, MSF.ACTIVE, "stopped an " .. event .. " event without data")
    if owner:HasTag("player") and not Refresh(owner, event) then
        -- A player who joins with the scarf in the box gets it before Content Expansion starts listening.
        owner:DoTaskInTime(1, function()
            if not Refresh(owner, event) then
                MSF.NotFound(FIX, false, "Content Expansion's refresh of the Ripple Scarf's protection")
            end
        end)
    end
end

MSF.Install(FIX, MSF.GetMod(CE), function()
    local clean = {} -- the events that the scarf no longer sends without data
    local function Clean(event)
        clean[event] = true
        if clean.itemget and clean.itemlose then
            MSF.NotFound(FIX, true, "Content Expansion's Ripple Scarf")
        end
    end

    MSF.ExpectPrefab(FIX, SCARF)
    AddPrefabPostInit(SCARF, function(inst)
        if not G.TheWorld.ismastersim then
            return
        elseif inst.EnableOrnamentEffect == nil and inst.DisableOrnamentEffect == nil then
            -- Without them the scarf sends nothing, as long as the ornament box still works through them.
            MSF.NotFound(FIX, G.rawget(G, "CE_Ornament_RefreshItem") ~= nil, "Content Expansion's Ripple Scarf")
            return
        end
        for name, event in pairs(EVENTS) do
            local effect = inst[name]
            if effect == nil then
                Clean(event)
            else
                inst[name] = function(item, owner, ...)
                    local target = owner or item._ce_ornament_owner
                    if target == nil or not target:IsValid() then
                        return effect(item, owner, ...)
                    end
                    local push, previous, sent = target.PushEvent, G.rawget(target, "PushEvent"), false
                    local function forward(entity, pushed, data, ...)
                        if entity == target and pushed == event and data == nil then
                            sent = true
                            return Deliver(target, event)
                        end
                        return push(entity, pushed, data, ...)
                    end
                    target.PushEvent = forward
                    local ok, result = G.pcall(effect, item, owner, ...)
                    if G.rawget(target, "PushEvent") == forward then
                        target.PushEvent = previous
                    end
                    if not ok then
                        G.error(result, 0)
                    end
                    if not sent then
                        Clean(event)
                    end
                    return result
                end
            end
        end
    end)
end)
