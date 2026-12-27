-- When Content Expansion changes the plan of its Wagstaff laboratories, it clears the old ones the first time a world opens
-- and builds them somewhere else. It clears by name, up to 34 units around: the players' chests, ice boxes, stone walls and
-- catapults went too, with what they held, and so did the lava ponds and hot springs of the world.
-- Content Expansion still picks what to clear, but only what is part of a laboratory goes: the same thing, in its place in the
-- plan, with nothing of the players inside or on top. The plan is the new one, so scrap and machinery go wherever they are
-- in the laboratory: if the fence changes, the old one does not stay.
local G = GLOBAL
local FIX = "guard_ce_labs"
local CE, FILE = "3796700387", "scripts/prefabs/ce_wagstaff_labs.lua"
local MARKER = "ce_wagstaff_lab_marker"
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

MSF.Install(FIX, MSF.GetMod(CE), function(ce)
    if ce.msf_labs then
        return "another copy of this mod does it"
    end
    local retrofit, labs, slot, clear, names
    for _, fn in ipairs(ce.postinitfns.PrefabPostInit.world or {}) do
        if MSF.FromFile(fn, CE, FILE) then
            retrofit = retrofit or G.select(2, Slot(fn, "RetrofitAll"))
        end
    end
    if retrofit then
        labs = G.select(2, Slot(retrofit, "LABS"))
        slot, clear = Slot(retrofit, "ClearOldLabMarkers")
        names = clear and G.select(2, Slot(clear, "CLEAN_NEAR_PREFABS"))
    end
    G.assert(labs and names, "Content Expansion's clearing of old laboratories changed")

    ce.msf_labs = true
    MSF.SetUpvalue(retrofit, slot, function(...)
        local near, part, chests = {}, {}, {}
        for _, marker in pairs(G.Ents) do
            if marker.prefab == MARKER and marker:IsValid() then
                local x, y, z = marker.Transform:GetWorldPosition()
                local lab = labs[marker.ce_lab_id]
                for _, ent in ipairs(G.TheSim:FindEntities(x, y, z, REACH)) do
                    local ex, _, ez = ent.Transform:GetWorldPosition()
                    near[ent] = true
                    -- the marker stands half a unit from the corner that the plan is measured from
                    part[ent] = part[ent] or InPlan(ent.prefab, ex - x + 0.5, ez - z + 0.5, lab and lab.layout or {})
                    if ent.prefab == "terrariumchest" and part[ent] and ent.components.container
                        and Untouched(ent.components.container, marker.ce_lab_id) then
                        chests[ent] = marker.ce_lab_id
                    end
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
end)
