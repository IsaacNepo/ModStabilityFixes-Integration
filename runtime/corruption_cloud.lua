-- The Lunar Corruption makes every player's computer spawn effects of the game. The cloud around each corruption
-- mass spawns 200 to 450 a minute, each Moon Grass and Moon Reeds 12 to 60, and each rainbow gem 15. These effects have
-- two parts. The one on screen is reused by the game. The other is invisible, and the game clears it only on the server
-- (RestartFx in prefabs/fx.lua). On a player's computer it stayed until the world was loaded again. The marks that a
-- player taken over by the corruption leaves on the ground stayed too, in plain sight.
-- Only what the code of these prefabs spawns is followed. The Moon Altars, the Crabking and other mods use the same
-- effects and are left alone.
local G = GLOBAL
local FIX = "guard_corruption_cloud"
local MARK = "compat_guarded_corruption_cloud" -- for other compatibility mods that carry this guard
local LC = "3738419726"
-- The server clears them after 1 second. Waiting longer tells whether The Lunar Corruption already does the same.
local WAIT = 2

local function ClearLater(fx, source)
    -- The cloud and the plants go away with the player's distance, and their tasks with them. The world stays.
    G.TheWorld:DoTaskInTime(WAIT, function()
        if fx:IsValid() then
            fx:Remove()
            MSF.Report(FIX, MSF.ACTIVE, "clearing the leftovers of " .. source)
        else
            MSF.Report(FIX, MSF.NOT_NEEDED, "the leftovers of " .. source .. " are already cleared")
        end
    end)
end

-- This one is a mark on the ground, and it is seen. On the server it comes up, stays for 1 second and fades
-- (prefabs/lunar_goop_trail_fx.lua). On a player's computer it came up and never went away.
local function FadeLater(fx, source)
    G.TheWorld:DoTaskInTime(1.5, function()
        -- Still in its first animation: nobody else is taking care of it.
        if fx:IsValid() and fx.AnimState:IsCurrentAnimation("trail1_pre") then
            fx.AnimState:PlayAnimation("trail1_pst")
            fx.AnimState:SetDeltaTimeMultiplier(.5)
            G.TheWorld:DoTaskInTime(1.2, function()
                if fx:IsValid() then
                    fx:Remove()
                end
            end)
            MSF.Report(FIX, MSF.ACTIVE, "fading the marks of " .. source)
        else
            MSF.Report(FIX, MSF.NOT_NEEDED, "the marks of " .. source .. " already go away")
        end
    end)
end

local SOURCES = {
    { "lunar_goop_cloud_fx_corruption", "moon_altar_link_fx", ClearLater },
    { "grass_moon", "crab_king_shine", ClearLater },
    { "reeds_moon", "crab_king_shine", ClearLater },
    { "player_hosted_corruption", "lunar_goop_trail_fx", FadeLater }, -- a player taken over by the corruption
    -- The gem shines through a component. Its other users have it only on the server.
    { "rainbowgem", "crab_king_shine", ClearLater, "components/super_rainbowglint" },
}

local function Follow(prefab, source, effect, finish, component)
    if G.TheWorld.ismastersim then
        return -- a server, or a player hosting without caves: the game clears them here
    elseif G.rawget(prefab, MARK) then
        MSF.Report(FIX, MSF.NOT_NEEDED, source .. " is already protected by another mod")
        return
    end
    local found, outer = false, prefab.fn
    if component ~= nil then
        outer = G.require(component).SpawnFX
    end
    -- Not a search: this visits every function that the outer one keeps, and none is accepted. Some are created
    -- inside the constructor, and a new function starts with the environment of the one that creates it.
    MSF.FindWrapped(outer, function(fn)
        if MSF.FromMod(fn, LC) then
            found = true
            local env = G.getfenv(fn)
            G.setfenv(fn, G.setmetatable({ SpawnPrefab = function(name, ...)
                local fx = env.SpawnPrefab(name, ...)
                if name == effect and fx ~= nil then
                    finish(fx, source)
                end
                return fx
            end }, { __index = env, __newindex = env }))
        end
    end)
    if found then
        G.rawset(prefab, MARK, true)
    else
        MSF.NotFound(FIX, false, "The Lunar Corruption's " .. source)
    end
end

MSF.Install(FIX, MSF.GetMod(LC), function()
    for _, pair in ipairs(SOURCES) do
        local source, effect, finish, component = pair[1], pair[2], pair[3], pair[4]
        MSF.ExpectPrefab(FIX, source, function(prefab) Follow(prefab, source, effect, finish, component) end)
    end
end)
