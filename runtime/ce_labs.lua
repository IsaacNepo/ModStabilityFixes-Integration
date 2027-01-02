-- When Content Expansion changes the plan of its Wagstaff laboratories, it clears the old ones the first time a world opens
-- and builds them somewhere else. It clears by name, up to 34 units around: the players' chests, ice boxes, stone walls and
-- catapults went too, with what they held, and so did the lava ponds and hot springs of the world.
-- Content Expansion still picks what to clear, but only what is part of a laboratory goes: the same thing, in its place in the
-- plan, with nothing of the players inside or on top. The plan is the new one, so scrap and machinery go wherever they are
-- in the laboratory: if the fence changes, the old one does not stay.
-- Since 1.0.1.21 the laboratories are built again where they were. Content Expansion itself leaves most of that alone, but not
-- the players' scrap walls around, nor what lies on the ground, nor a flower or a drawing that they left on one of its tables:
-- those fall to the ground now. It also clears each piece of Wagstaff's floor "without a
-- laboratory", and it does not see the laboratories there: FindEntities never returns their markers, which are CLASSIFIED. So
-- each time a world opened, all the floors, fences and machinery could go, with those of the Shipwrecked junkyard and of the
-- arena that the players build for Wagstaff at sea, which cannot be built again on land. That search no longer runs.
local G = GLOBAL
local FIX = "guard_ce_labs"
local CE, FILE = "3796700387", "scripts/prefabs/ce_wagstaff_labs.lua"
local MARKER = "ce_wagstaff_lab_marker"
local MARK = "compat_guarded_ce_orphan_labs" -- on Content Expansion's mod, shared with other compatibility mods
local REACH = 64 -- farther than the clearing goes
local HALF = 14 -- the fence is 11 units from the centre
local SCRAP = { wagstaff_machinery = true, wall_scrap = true, fence_junk = true, junk_pile = true }
local EXACT, DECOR = 0.1, 0.75 -- what stands on a table is not exactly at its centre
-- Placed outside the plan, by CE_WagstaffLab_SetupSite and SpawnLayoutAt.
local SITE = {
    { "lightning_rod", 3, 6 }, { "winona_catapult", -7, 3 }, { "winona_catapult", -3, 7 }, { "winona_spotlight", -5, 7 },
    { "winona_battery_low", -7, 7 }, { "terrariumchest", 5, -3 }, { "lava_pond", 14, 2 },
    { "junk_pile", 8, -8 }, { "junk_pile", -8, -8 }, { "junk_pile", 8, 0 }, { "junk_pile", -8, 0 },
    { "junk_pile", 8, 8 }, { "junk_pile", -8, 4 }, { "junk_pile", 7, -3 }, { "junk_pile", -7, -3 },
}

-- What CE_WagstaffLab_SetupSite puts in the chest (FillLabChest), at most four of each.
local LOOT = { wagpunk_bits = true, dubloon = true, ce_optimism_potion_small = true, torch = true, gears = true,
    gunpowder = true, ce_lab_locator = true }

-- The research note of this laboratory is still there, and nothing that the players put in.
local function Untouched(container, id)
    local own, seen = "ce_lab_proto_" .. G.tostring(id), {}
    for _, item in pairs(container.slots) do
        local name = item.prefab
        local stack = item.components.stackable
        if seen[name] or stack and stack:StackSize() > 4 or not (LOOT[name] or name == own or name:find("^halloweenpotion_")) then
            return false
        end
        seen[name] = true
    end
    return seen[own] == true
end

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

local function InPlan(prefab, dx, dz, layout)
    local function At(x, z, reach)
        return math.abs(dx - x) <= reach and math.abs(dz - z) <= reach
    end
    if SCRAP[prefab] and At(0, 0, HALF) then
        return true
    end
    for _, piece in ipairs(SITE) do
        if piece[1] == prefab and At(piece[2], piece[3], EXACT) then
            return true
        end
    end
    for _, piece in ipairs(layout) do
        if piece.prefab == prefab and At(piece.x, piece.z, EXACT)
            or piece.place_decor == prefab and At(piece.x, piece.z, DECOR) then
            return true
        end
    end
    return false
end

-- A laboratory comes with an empty vase and a blank picture frame. What a player put in them, or put on a table in their place,
-- drops beside the table, as when the table is hammered. Farther than DECOR, or it would be taken for the laboratory's own.
local function DropFromTables(x, z, layout)
    for _, ent in ipairs(G.TheSim:FindEntities(x, 0, z, REACH)) do
        local taker = ent.components and ent.components.furnituredecortaker
        local item = taker and taker.decor_item
        if item and item:IsValid() then
            local tx, _, tz = ent.Transform:GetWorldPosition()
            local dx, dz, parts = tx - x + 0.5, tz - z + 0.5, item.components or {}
            local used = parts.vase and parts.vase:HasFlower() or parts.drawable and parts.drawable:GetImage() ~= nil
            if InPlan(ent.prefab, dx, dz, layout) and (used or not InPlan(item.prefab, dx, dz, layout)) then
                taker:TakeItem()
                local angle = math.random() * 2 * math.pi
                tx, tz = tx + 1.5 * math.cos(angle), tz + 1.5 * math.sin(angle)
                if item.Physics then
                    item.Physics:Teleport(tx, 0, tz)
                else
                    item.Transform:SetPosition(tx, 0, tz)
                end
            end
        end
    end
end

-- Runs Content Expansion's clearing of those laboratories, and refuses the removal of what is not part of them.
local function ClearOnly(sites, labs, names, clear, ...)
    local near, part, chests = {}, {}, {}
    for _, site in ipairs(sites) do
        local lab = labs[site.id]
        for _, ent in ipairs(G.TheSim:FindEntities(site.x, 0, site.z, REACH)) do
            local ex, _, ez = ent.Transform:GetWorldPosition()
            near[ent] = true
            -- the marker stands half a unit from the corner that the plan is measured from
            part[ent] = part[ent] or InPlan(ent.prefab, ex - site.x + 0.5, ez - site.z + 0.5, lab and lab.layout or {})
            if ent.prefab == "terrariumchest" and part[ent] and ent.components.container
                and Untouched(ent.components.container, site.id) then
                chests[ent] = site.id
            end
        end
    end

    local removes, kept = {}, 0
    for ent in pairs(near) do
        local parts = ent.components or {}
        local decor = parts.furnituredecortaker and parts.furnituredecortaker.decor_item
        -- by name: what a piece removes along with itself, such as its glow, has to go
        if names[ent.prefab] and (not part[ent] or parts.container and not parts.container:IsEmpty() or decor and not part[decor]) then
            removes[ent] = G.rawget(ent, "Remove") or false
            ent.Remove = function()
                kept = kept + 1
            end
        end
    end
    local ok, message = G.pcall(clear, ...)
    for ent, remove in pairs(removes) do
        ent.Remove = remove or nil
    end
    G.assert(ok, message)
    return chests, kept
end

-- Up to 1.0.1.20: everything is cleared in one go, and the laboratories are built somewhere else.
local function GuardMove(retrofit, labs, slot, clear)
    local names = G.select(2, Slot(clear, "CLEAN_NEAR_PREFABS"))
    G.assert(labs and names, "Content Expansion's clearing of old laboratories changed")
    MSF.SetUpvalue(retrofit, slot, function(...)
        local sites = {}
        for _, marker in pairs(G.Ents) do
            if marker.prefab == MARKER and marker:IsValid() then
                local x, _, z = marker.Transform:GetWorldPosition()
                table.insert(sites, { x = x, z = z, id = marker.ce_lab_id or "" })
            end
        end
        local chests, kept = ClearOnly(sites, labs, names, clear, ...)

        -- A chest that nobody touched holds the research note, which exists once in the world. It goes when its laboratory
        -- is built again, before the new chest is filled; if there is no place for the laboratory, it stays.
        if G.next(chests) ~= nil then
            local place_slot, place = Slot(retrofit, "PlaceLab")
            if place == nil then -- never an error here: the server would stop each time the world opens
                MSF.Log(FIX .. ": Content Expansion's building of laboratories changed, so the old chests stay")
            else
                MSF.SetUpvalue(retrofit, place_slot, function(id, ...)
                    local built = place(id, ...)
                    for chest, lab in pairs(chests) do
                        if built and lab == id then
                            chests[chest] = nil
                            if chest:IsValid() then
                                chest:Remove()
                            end
                        end
                    end
                    return built
                end)
            end
        end
        MSF.Log(FIX .. ": old laboratories cleared, " .. kept .. " things that are not part of them were kept")
    end)
end

-- Runs Content Expansion's search for floors without a laboratory on a small map of its own, where nothing can be lost. The
-- map has a laboratory with its marker, and three pieces of floor that were never one. Does it clear any of them?
local function ClearsOthers(orphans)
    local floor, env, cleared = G.WORLD_TILES.WAGSTAFF_FLOOR, G.getfenv(orphans), false
    local tags = { CLASSIFIED = true, [MARKER] = true, [MARKER .. "_rocky"] = true }
    local marker = { prefab = MARKER, ce_lab_id = "rocky", IsValid = function() return true end,
        HasTag = function(_, tag) return tags[tag] == true end, Transform = { GetWorldPosition = function() return 0, 0, 0 end } }
    local map = {
        GetSize = function() return 40, 40 end,
        GetTile = function(_, x, z)
            return (math.abs(x - 10) <= 2 and math.abs(z - 10) <= 2 or z == 30 and x >= 30 and x <= 32) and floor or 0
        end,
        GetTileCenterPoint = function(_, x, z) return (x - 10) * 4, 0, (z - 10) * 4 end,
    }
    local sim = {
        -- as the engine does: what is CLASSIFIED is only found by those who ask for it
        FindEntities = function(_, x, _, z, radius, must)
            return table.contains(must or {}, "CLASSIFIED") and x * x + z * z <= radius * radius and { marker } or {}
        end,
        FindFirstEntityWithTag = function(_, tag) return tags[tag] and marker or nil end,
    }
    local put = {}
    for _, name in ipairs({ "ClearLabEntitiesAt", "ClearLabFloorsAt" }) do
        local slot, real = Slot(orphans, name)
        if slot == nil then
            return true
        end
        put[slot] = real
    end
    for slot in pairs(put) do
        MSF.SetUpvalue(orphans, slot, function() cleared = true return 0 end)
    end
    G.setfenv(orphans, G.setmetatable({ TheSim = sim, TheWorld = { Map = map }, Ents = { marker }, print = function() end }, { __index = env }))
    local ok = G.pcall(orphans)
    G.setfenv(orphans, env)
    for slot, real in pairs(put) do
        MSF.SetUpvalue(orphans, slot, real)
    end
    return cleared or not ok
end

-- Since 1.0.1.21: each laboratory is cleared and built again where it is.
local function GuardRebuild(ce, labs, rebuild)
    local clear = G.select(2, Slot(rebuild, "ClearLabEntitiesAt"))
    local chosen = clear and G.select(2, Slot(clear, "ShouldCleanLabEntity"))
    local names = chosen and G.select(2, Slot(chosen, "CLEAN_NEAR_PREFABS"))
    G.assert(labs and names, "Content Expansion's clearing of old laboratories changed")

    local function Protect()
        -- Other functions of that file share these two, so changing them here changes them for all.
        local slot, orphans = Slot(rebuild, "ClearOrphanLabSites")
        if orphans ~= nil and not G.rawget(ce, MARK) then
            if MSF.FromFile(orphans, CE, FILE) and not ClearsOthers(orphans) then
                MSF.Log(FIX .. ": Content Expansion no longer clears floors that are not a laboratory's")
            else
                G.rawset(ce, MARK, true)
                MSF.SetUpvalue(rebuild, slot, function() return 0 end)
            end
        end
        slot, clear = Slot(rebuild, "ClearLabEntitiesAt")
        MSF.SetUpvalue(rebuild, slot, function(x, z, marker, id, ...)
            if x and z then
                DropFromTables(x, z, labs[id] and labs[id].layout or {})
            end
            local _, kept = ClearOnly({ { x = x, z = z, id = id } }, labs, names, clear, x, z, marker, id, ...)
            MSF.Log(FIX .. ": laboratory cleared, " .. kept .. " things that are not part of it were kept")
        end)
    end
    -- Content Expansion starts four seconds after this.
    AddPrefabPostInit("world", function()
        if G.TheWorld.ismastersim then
            local ok, reason = G.pcall(Protect)
            if not ok then
                MSF.Report(FIX, MSF.MISSING, reason)
            end
        end
    end)
end

MSF.Install(FIX, MSF.GetMod(CE), function(ce)
    if ce.msf_labs then
        return "another copy of this mod does it"
    end
    local retrofit
    for _, fn in ipairs(ce.postinitfns.PrefabPostInit.world or {}) do
        if MSF.FromFile(fn, CE, FILE) then
            retrofit = retrofit or G.select(2, Slot(fn, "RetrofitAll"))
        end
    end
    G.assert(retrofit, "Content Expansion's clearing of old laboratories changed")
    local labs, rebuild = G.select(2, Slot(retrofit, "LABS")), G.select(2, Slot(retrofit, "RelayoutLabsInPlace"))
    local slot, clear = Slot(retrofit, "ClearOldLabMarkers")
    if clear then
        GuardMove(retrofit, labs, slot, clear)
    else
        G.assert(rebuild, "Content Expansion's clearing of old laboratories changed")
        GuardRebuild(ce, labs, rebuild)
    end
    ce.msf_labs = true
end)
