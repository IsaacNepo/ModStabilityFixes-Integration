-- Crashes of The Lunar Corruption 1.32 and 1.32.1: something is used where it does not exist.
-- 1. A corruption mass is killed: OnDeath calls ClearPullVisuals, a local function written further down in the file.
-- 2. A corrupted beefalo: in 1.32 ShouldWakeUp calls UpdateAntlerAndEyeFlames, also written further down (it crashed asleep).
--    1.32.1 moved that one up, above the AttachEyeFlames that it calls: the server crashes at nightfall, tame or not.
-- 3. Whoever used a white or rainbow gem leaves while its light is out: the light removes itself with "inst", which is not there.
-- 4. A corrupted beefalo is revived with the Gloom Bell: the game's stategraph asks for its beard, and it has none.
-- 5. A player under the Nightberry's night vision, near a mass, crashes that player's game: a colour is missing.
local G = GLOBAL
local FIX = "guard_corruption_crashes"
local LC = "3738419726"

-- Only this function sees the name. Nothing is added to the game's own globals.
local function Give(fn, name, value)
    local env = G.getfenv(fn)
    G.setfenv(fn, G.setmetatable({ [name] = value }, { __index = env, __newindex = env }))
end

-- Nothing in that file keeps its AttachEyeFlames, so it cannot be reached: this one does the same. That mod removes the flames.
local function EyeFlame(inst)
    local fx = G.CreateEntity()
    fx:AddTag("FX")
    fx.persists = false
    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:AddFollower()
    fx.AnimState:SetBank("lunar_flame")
    fx.AnimState:SetBuild("lunar_flame")
    fx.AnimState:PlayAnimation("flameanim", true)
    fx.AnimState:SetMultColour(1, 1, 1, .6)
    fx.AnimState:SetLightOverride(.1)
    fx.AnimState:SetBloomEffectHandle("shaders/anim.ksh")
    fx.entity:SetParent(inst.entity)
    fx.Follower:FollowSymbol(inst.GUID, "beefalo_eye", 0, 0, 0, true)
    local frames = fx.AnimState:GetCurrentAnimationNumFrames()
    if frames > 0 then
        fx.AnimState:SetFrame(math.random(frames) - 1)
    end
    return fx
end

local function AttachEyeFlames(inst)
    if not G.TheNet:IsDedicated() then -- the caller asks if it has them
        inst.eyefxl, inst.eyefxr = EyeFlame(inst), EyeFlame(inst)
    end
end

local LIGHT = { Remove = function(light) light:Remove() end }

-- prefab, then each function of that file with the name it lacks, and our own if the one of that mod cannot be reached
local LACKS = {
    { "corruption_rift", { "OnDeath", "ClearPullVisuals" } },
    { "beefalo_corrupt", { "ShouldWakeUp", "UpdateAntlerAndEyeFlames" },
        { "UpdateAntlerAndEyeFlames", "AttachEyeFlames", AttachEyeFlames } },
    { "whitegem", { "SpawnOrbitLight", "inst", LIGHT } },
    { "rainbowgem", { "SpawnOrbitLight", "inst", LIGHT } },
}

-- true: given; false: no need; nil: not as expected
local function GiveLocal(prefab, caller, name, ours)
    -- the constructor keeps both functions
    local maker = MSF.FindWrapped(prefab.fn, function(fn)
        return MSF.FromMod(fn, LC) and type(MSF.Upvalue(fn, caller)) == "function"
    end)
    if maker == nil then
        return nil
    end
    local fn = MSF.Upvalue(maker, caller)
    local value = ours or MSF.Upvalue(maker, name)
    if MSF.Upvalue(fn, name) ~= nil or value == nil then
        return false -- it has it, or nothing in the file has that name any more, so nobody calls it
    end
    Give(fn, name, value)
    return true
end

local function GiveAll(prefab, lacks)
    local given, changed = false, false
    for i = 2, #lacks do
        local done = GiveLocal(prefab, G.unpack(lacks[i]))
        given, changed = given or done, changed or done == nil
    end
    if changed then
        MSF.NotFound(FIX, false, "The Lunar Corruption's " .. lacks[1])
    elseif not given then
        MSF.NotFound(FIX, true, lacks[1])
    end
end

-- Its copy of components/ambientlighting.lua asks every table of night vision for CORRUPT_MOON_COLOUR, and only its own two
-- have it. The one of the Nightberry gives its colour as "default", and it is used here too: the light stays as the game wants.
local function FillColour(colours)
    if type(colours) == "table" and colours.CORRUPT_MOON_COLOUR == nil then
        local phases = colours.PHASE_COLOURS and colours.PHASE_COLOURS.default
        colours.CORRUPT_MOON_COLOUR = colours.default or phases and phases.night
    end
end

MSF.Install(FIX, MSF.GetMod(LC), function()
    local ok, class = G.pcall(G.require, "components/the_lunar_corruption")
    if not ok or type(class) ~= "table" then
        return "only 1.32 and newer have these defects"
    end
    for _, lacks in ipairs(LACKS) do
        MSF.ExpectPrefab(FIX, lacks[1], function(prefab) GiveAll(prefab, lacks) end)
    end
    AddStategraphPostInit("beefalo", function(sg)
        local revive = sg.states.revive
        local exit = revive and revive.onexit
        if exit ~= nil then
            revive.onexit = function(inst, ...)
                local none = inst.components.beard == nil
                if none then
                    inst.components.beard = { EnableGrowth = function() end }
                end
                exit(inst, ...)
                if none then
                    inst.components.beard = nil
                end
            end
        end
    end)
    AddComponentPostInit("playervision", function(vision)
        local set = vision.SetForcedNightVisionAmbientOverrides
        vision.SetForcedNightVisionAmbientOverrides = function(self, colours, ...)
            FillColour(colours)
            return set(self, colours, ...)
        end
    end)
end)
