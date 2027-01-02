-- Content Expansion adds its islands to worlds that already exist. It takes the square of sea closest to the middle of the
-- map, about 150 units wide, and deletes everything that was saved there, except for some fifteen things that it knows: a boat
-- of another kind, a fish farm, a chest or a dropped item went with it. Since 1.0.1.21 the Armor Isle is added to every world
-- that lacks it, even with the option for islands off.
-- Here a place is only good if all that it holds is the sea's own. The next place is tried instead, and without a good one
-- the world stays as it is.
local G = GLOBAL
local FIX = "guard_ce_retrofit"
local MARK = "compat_guarded_ce_retrofit" -- on CE_RetrofitIslands, shared with other compatibility mods that carry this guard
local CE, FILE = "3796700387", "scripts/map/ce_retrofit_islands.lua"
local ISLANDS = { "CERetrofitting_ArmorIsle", "CERetrofitting_IceIsland", "CERetrofitting_OasisIsland" }
local PLACE, SEARCH = "TryToAddLayout", "FindEntsInArea"
local CELL = 64

-- Common at sea, and no player can build, plant, release or drop one. Leave out what only looks natural: coral, sea fronds,
-- jellyfish, seaweed, kelp and trees can be the players'. Leave out what is rare or holds something, such as shipwrecks.
local NATURAL = {}
for _, name in ipairs({
    "seastack", "seastack_spawner_rough", "seastack_spawner_swell", "saltstack", "cookiecutter", "cookiecutter_spawner",
    "waterplant_spawner_rough", "boatfragment03", "boatfragment04", "boatfragment05",
    -- Island Adventures
    "solofish", "solofish_spawner", "swordfish", "swordfish_spawner", "stungray", "stungray_spawner", "ballphin_spawner",
    "jellyfish_spawner", "rainbowjellyfish_spawner", "bioluminescence", "bioluminescence_spawner", "fishinhole",
    "seagullspawner", "oceanfog",
    -- Heap of Foods, Uncompromising Mode
    "kyno_puffermonster", "kyno_puffermonster_spawner", "kyno_dogfish", "kyno_dogfish_spawner", "kyno_swordfish",
    "kyno_swordfish_spawner", "kyno_jellyfish_spawner", "kyno_jellyfish_rainbow_spawner",
    "oceanfishableflotsam_water", "sludgestack",
}) do
    NATURAL[name] = true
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

-- What is not the sea's own, by the cell of the map where it is: the same list is asked about for hundreds of places.
local function ByCell(entities)
    local cells = {}
    for prefab, list in pairs(entities) do
        if not NATURAL[prefab] then
            for _, ent in ipairs(list) do
                local x, z = ent.x or 0, ent.z or 0
                local key = math.floor(x / CELL) .. " " .. math.floor(z / CELL)
                cells[key] = cells[key] or {}
                table.insert(cells[key], { x, z })
            end
        end
    end
    return cells
end

local function Holds(cells, left, top, size)
    for cx = math.floor(left / CELL), math.floor((left + size) / CELL) do
        for cz = math.floor(top / CELL), math.floor((top + size) / CELL) do
            for _, at in ipairs(cells[cx .. " " .. cz] or {}) do
                if at[1] >= left and at[1] <= left + size and at[2] >= top and at[2] <= top + size then
                    return true
                end
            end
        end
    end
    return false
end

MSF.Install(FIX, MSF.GetMod(CE), function()
    local islands, place, search = G.rawget(G, "CE_RetrofitIslands"), nil, nil
    for _, name in ipairs(ISLANDS) do
        place = place or islands and islands[name] and G.select(2, Slot(islands[name], PLACE))
    end
    search = place and G.select(2, Slot(place, SEARCH))
    G.assert(MSF.FromFile(search, CE, FILE), "Content Expansion's way of adding islands to old worlds changed")

    -- It refuses a place by returning nothing. If it does that for things like these, the author corrected it. The last one
    -- does not exist: a list of names to keep would never have what comes from other mods.
    local careful = true
    for _, prefab in ipairs({ "treasurechest", "boat_row", "goldnugget", "mussel_farm", "msf_from_some_other_mod" }) do
        local ok, found = G.pcall(search, { [prefab] = { { x = 5, z = 5 } } }, 0, 0, 10, {})
        careful = careful and ok and found == nil
    end
    if careful then
        return "Content Expansion already keeps what is at sea"
    end

    -- The islands are added right after the world is made, before anything saved appears in it.
    AddPrefabPostInit("world", function(world)
        if not G.TheWorld.ismastersim then
            return
        elseif G.rawget(islands, MARK) then
            MSF.Report(FIX, MSF.NOT_NEEDED, "another mod does it")
            return
        end
        G.rawset(islands, MARK, true)
        local slot, find = Slot(place, SEARCH)
        local known, cells, skipped, added = nil, nil, 0, false
        MSF.SetUpvalue(place, slot, function(entities, left, top, size, ...)
            if entities ~= known then
                known, cells = entities, ByCell(entities)
            end
            if Holds(cells, left, top, size) then
                skipped = skipped + 1
                return nil
            end
            local found = find(entities, left, top, size, ...)
            if found ~= nil then
                added, known = true, nil -- the island brings its own things: the next one needs a new list
            end
            return found
        end)
        world:DoTaskInTime(0, function()
            known, cells = nil, nil
            if skipped > 0 then
                MSF.Log(FIX .. ": " .. skipped .. " places at sea were left alone, because what they hold could be the players'"
                    .. (added and "" or "; no other place was free, so no island was added"))
            end
        end)
    end)
end)
