-- Crashes of The Lunar Corruption 1.32.4:
-- 1. Whoever used a white gem leaves while its light is out: whitegem.lua:47 checks
--    "caster == nil or not caster:IsValid() and lightinst == nil" (so cleanup is skipped when the caster leaves)
--    and line 49 still calls inst.Remove where inst is nil.
-- 2. Using a rainbow gem near a tree or boulder: superform.lua:94 (BreakNearby) passes undeclared global "inst"
--    instead of "self.inst" to WorkedBy, crashing under strict globals.
-- 3. A corrupted beefalo is revived with the Gloom Bell: the game's stategraph asks for its beard, and it has none.
-- 4. A player under the Nightberry's night vision near a mass crashes that player's game: ambientlighting.lua:165
--    falls back to currentcolourset.default (a table) instead of .default.colour, crashing LerpColour on b.x.
-- (1.32.3 and 1.32.4 already fixed corruption_rift's ClearPullVisuals, beefalo_corrupt's flame order,
--  rainbowgem's old orbit light, and superform's locomotor lines.)
local G = GLOBAL
local FIX = "guard_corruption_crashes"
local LC = "3738419726"

local function Pack(...)
    return { n = G.select("#", ...), ... }
end

-- Lua 5.1 stores every string constant null-terminated, preceded by its length whose top byte is \0.
-- Non-5.1 bytecode (such as LuaJIT) uses another layout, so assume the name may be used.
local function UsesName(fn, name)
    local ok, code = G.pcall(G.string.dump, fn)
    if not ok or type(code) ~= "string" or code:sub(1, 4) ~= "\27Lua" then
        return true
    end
    return code:find("\0" .. name .. "\0", 1, true) ~= nil
end

local LIGHT = { Remove = function(light)
    if light ~= nil and (light.IsValid == nil or light:IsValid()) then
        light:Remove()
    end
end }

local function GuardWhiteGem(prefab)
    local maker = MSF.FindWrapped(prefab.fn, function(fn)
        return MSF.FromMod(fn, LC) and type(MSF.Upvalue(fn, "SpawnOrbitLight")) == "function"
    end)
    if maker == nil then
        MSF.NotFound(FIX, false, "The Lunar Corruption's whitegem")
        return
    end
    local fn, slot = MSF.Upvalue(maker, "SpawnOrbitLight")
    -- Keep guarding even if "inst" is fixed: line 47 can still skip cleanup, and the wrapper only acts once the caster is invalid.
    if not UsesName(fn, "stafflight") then
        MSF.NotFound(FIX, true, "whitegem")
        return
    end
    local env = G.getfenv(fn)
    local current_caster, pending_light, prev_periodic
    G.setfenv(fn, G.setmetatable({
        inst = LIGHT,
        SpawnPrefab = function(prefab_name, ...)
            local ent = env.SpawnPrefab(prefab_name, ...)
            if prefab_name == "stafflight" and ent ~= nil and current_caster ~= nil then
                local caster = current_caster
                local periodic = ent.DoPeriodicTask
                pending_light, prev_periodic = ent, G.rawget(ent, "DoPeriodicTask")
                ent.DoPeriodicTask = function(target, period, task, ...)
                    if target == ent and period == 0 and type(task) == "function" then
                        ent.DoPeriodicTask = prev_periodic
                        pending_light = nil
                        local orig, stopped = task, false
                        task = function(lightinst, ...)
                            if not caster:IsValid() then
                                if not stopped and lightinst ~= nil then
                                    stopped = true
                                    if lightinst._orbittask ~= nil then
                                        lightinst._orbittask:Cancel()
                                        lightinst._orbittask = nil
                                    end
                                    if lightinst.AnimState ~= nil then
                                        lightinst.AnimState:PlayAnimation("disappear")
                                    end
                                    lightinst:DoTaskInTime(1, LIGHT.Remove)
                                end
                                return
                            end
                            return orig(lightinst, ...)
                        end
                    end
                    return periodic(target, period, task, ...)
                end
            end
            return ent
        end,
    }, { __index = env, __newindex = env }))
    MSF.SetUpvalue(maker, slot, function(caster, ...)
        local prev_caster, prev_light, prev_fn = current_caster, pending_light, prev_periodic
        current_caster, pending_light, prev_periodic = caster, nil, nil
        local args, res = Pack(...)
        local ok, err = G.xpcall(function()
            res = Pack(fn(caster, G.unpack(args, 1, args.n)))
        end, MSF.CaptureTraceback)
        if pending_light ~= nil then
            pending_light.DoPeriodicTask = prev_periodic
        end
        current_caster, pending_light, prev_periodic = prev_caster, prev_light, prev_fn
        if not ok then
            G.error(err, 0)
        end
        return G.unpack(res, 1, res.n)
    end)
end

-- In 1.32.4, SuperForm:BreakNearby passes undeclared global "inst" instead of "self.inst" to WorkedBy (:94).
-- Give only BreakNearby's environment that name during the call, bound to self.inst.
local function GuardSuperForm()
    if not G.TheWorld.ismastersim then
        return
    end
    local ok, class = G.pcall(G.require, "components/superform")
    if ok and type(class) == "table" and G.rawget(class, "_msf_superform") then
        return
    end
    local orig = ok and type(class) == "table" and MSF.FindWrapped(class.BreakNearby, function(fn)
        return MSF.FromMod(fn, LC)
    end) or nil
    if orig == nil then
        MSF.NotFound(FIX, false, "The Lunar Corruption's superform")
        return
    end
    if MSF.Upvalue(orig, "inst") ~= nil or not UsesName(orig, "inst") or not UsesName(orig, "WorkedBy") then
        MSF.NotFound(FIX, true, "superform")
        return
    end
    G.rawset(class, "_msf_superform", true)
    local env = G.getfenv(orig)
    local current_inst, used
    G.setfenv(orig, G.setmetatable({}, {
        __index = function(_, key)
            if key == "inst" and current_inst ~= nil then
                used = true
                return current_inst
            end
            return env[key]
        end,
        __newindex = env,
    }))
    local wrapped = class.BreakNearby
    class.BreakNearby = function(self, ...)
        local prev, prev_used = current_inst, used
        current_inst, used = type(self) == "table" and self.inst or nil, false
        local args, res = Pack(...)
        local ok, err = G.xpcall(function()
            res = Pack(wrapped(self, G.unpack(args, 1, args.n)))
        end, MSF.CaptureTraceback)
        local hit = used
        current_inst, used = prev, prev_used
        if not ok then
            G.error(err, 0)
        end
        if hit then
            MSF.Report(FIX, MSF.ACTIVE, "fixed superform's BreakNearby")
        end
        return G.unpack(res, 1, res.n)
    end
end

-- Its copy of components/ambientlighting.lua asks every table of night vision for CORRUPT_MOON_COLOUR, and only its own two
-- have it (1.32.3-1.32.4 falls back to currentcolourset.default instead of .default.colour, which still crashes LerpColour).
-- The one of the Nightberry gives its colour as "default", and it is used here too: the light stays as the game wants.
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
    MSF.ExpectPrefab(FIX, "whitegem", GuardWhiteGem)
    AddSimPostInit(function()
        local ran, err = G.pcall(GuardSuperForm)
        if not ran then
            MSF.Report(FIX, MSF.MISSING, err)
        end
    end)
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
