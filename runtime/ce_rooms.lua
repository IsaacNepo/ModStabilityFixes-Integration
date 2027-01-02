-- Content Expansion's special rooms (Genesis, Boss Rush and mushroom houses) are beyond the east edge of the map. To make them
-- work, it wraps the game's questions about the ground, and each question first looks for a room there, with two searches
-- for entities. In the monsoon, Island Adventures' puddles ask about thousands of points a second, and the server lagged.
-- Every search goes through InSpecialBand or InSpecialRoom: answer "no" at once for a point inside the map.
-- Content Expansion does the same by itself since 1.0.1.21, and then there is nothing to fix.
local G = GLOBAL
local FIX = "guard_ce_rooms"
local CE, FILE = "3796700387", "scripts/ce_genesis_interior_init.lua"
local CHECKS = { "InSpecialBand", "InSpecialRoom" }
local KNOWN = { InGenesisBand = true, InBossRushBand = true, InMushroomHouseBand = true,
    InGenesisRoom = true, InBossRushRoom = true, InMushroomHouseRoom = true }
local ROOMS = { genesis_room = true, ce_bossrush_room = true, ce_mushroom_house_room = true }
local STEP = 40 -- the area around each kind of room is at least 100 units wide
-- If an update adds a kind of room or puts one inside the map, the fix stands aside: the lag is better than a broken room.
-- One of the searches is also wrong there: once a mushroom house was entered, it calls a whole strip of a very tall map a room.

local function Slot(fn, name)
    local i = 1
    while true do
        local key, value = G.debug.getupvalue(fn, i)
        if key == nil or key == name then
            return key and i, value
        end
        i = i + 1
    end
end

local function OnlyKnownRooms(fn)
    local i = 1
    while true do
        local key, value = G.debug.getupvalue(fn, i)
        if key == nil then
            return true
        elseif (type(value) == "function" or type(value) == "table") and not KNOWN[key] then
            return false
        end
        i = i + 1
    end
end

-- Do both checks answer for a point inside the map without asking about any kind of room?
local function SkipsTheMap(ground, half_w, half_h)
    local asked, compared = false, 0
    for _, name in ipairs(CHECKS) do
        local check, i = G.select(2, Slot(ground, name)), 1
        local rooms = {}
        while true do
            local key, value = G.debug.getupvalue(check, i)
            if key == nil then
                break
            elseif KNOWN[key] and type(value) == "function" then
                rooms[i] = value
                compared = compared + 1
            end
            i = i + 1
        end
        for slot in pairs(rooms) do
            MSF.SetUpvalue(check, slot, function() asked = true return false end)
        end
        for _, x in ipairs({ 0, 1 - half_w, half_w - 1 }) do
            for _, z in ipairs({ 0, 1 - half_h, half_h - 1 }) do
                asked = not G.pcall(check, x, z, 2) or asked
            end
        end
        for slot, value in pairs(rooms) do
            MSF.SetUpvalue(check, slot, value)
        end
    end
    return compared > 0 and not asked
end

if not MSF.GetMod(CE) or GetModConfigData(FIX) == false then
    return
end

-- The rooms themselves. One inside the map is found as soon as it is there, before anything in it touches the ground.
local rooms, OnRoom = {}, nil
AddPrefabPostInitAny(function(inst)
    if ROOMS[inst.prefab] then
        rooms[inst] = true
        inst:ListenForEvent("onremove", function() rooms[inst] = nil end)
        inst:DoTaskInTime(0, function() -- it gets its place right after it is made
            if OnRoom then
                OnRoom(inst)
            end
        end)
    end
end)

-- The map has no Lua functions while the mods load. Content Expansion wraps them in its own AddSimPostInit, which runs before
-- this one: the mod with the lowest priority is the last.
AddSimPostInit(function()
    MSF.Install(FIX, MSF.GetMod(CE), function(ce)
        if ce.msf_rooms then
            return "another copy of this mod does it"
        end
        -- Content Expansion's functions share these two, so changing them in one changes them in all.
        local ground = MSF.FindWrapped(G.Map.IsPassableAtPoint, function(fn)
            return MSF.FromFile(fn, CE, FILE) and Slot(fn, CHECKS[1]) and Slot(fn, CHECKS[2])
        end)
        G.assert(ground, "Content Expansion's search for its rooms changed")

        local w, h = G.TheWorld.Map:GetSize()
        local half_w, half_h = w * G.TILE_SCALE / 2, h * G.TILE_SCALE / 2
        if SkipsTheMap(ground, half_w, half_h) then
            return "Content Expansion no longer searches inside the map"
        end
        local searches, aside = {}, false
        for _, name in ipairs(CHECKS) do
            searches[name] = G.select(2, Slot(ground, name))
            G.assert(OnlyKnownRooms(searches[name]), "Content Expansion has a new kind of room")
        end
        local function Inside(inst)
            local x, _, z = inst.Transform:GetWorldPosition()
            return math.abs(x) < half_w and math.abs(z) < half_h, x, z
        end
        for room in pairs(rooms) do
            G.assert(not Inside(room), "Content Expansion has a room inside the map")
        end
        for x = -half_w, half_w - 1, STEP do
            for z = -half_h, half_h - 1, STEP do
                G.assert(not searches.InSpecialBand(x, z), "Content Expansion has a room inside the map")
            end
        end

        for _, name in ipairs(CHECKS) do
            local slot, search = Slot(ground, name)
            MSF.SetUpvalue(ground, slot, function(x, z, ...)
                if not aside and x and z and x > -half_w and x < half_w and z > -half_h and z < half_h then
                    return false
                end
                return search(x, z, ...)
            end)
        end

        ce.msf_rooms = true

        -- A room that appears later, or one that is not known: also ask where the players are, once a second.
        local watch
        local function StandAside(why)
            if not aside then
                aside = true
                watch:Cancel()
                MSF.Report(FIX, MSF.MISSING, why .. " a Content Expansion room inside the map, so the search is back")
            end
        end
        watch = G.TheWorld:DoPeriodicTask(1, function()
            for _, player in ipairs(G.AllPlayers) do
                local inside, x, z = Inside(player)
                if inside and searches.InSpecialRoom(x, z, 2) then
                    return StandAside("a player is in")
                end
            end
        end)
        OnRoom = function(room)
            if Inside(room) then
                StandAside("there is")
            end
        end
    end)
end)
