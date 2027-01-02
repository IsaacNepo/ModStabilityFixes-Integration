modimport("runtime/status.lua")

local G = GLOBAL
local LC = "3738419726"
local EPIC = "1615010027"
local SILVAN = "2734522150"
local SGP = "3535028474"
local CE = "3796700387"
local POND_OCEANTREE = "3675508496"
local HOF = "2334209327"
local UM = "2039181790"
local WARLY = "3798485532"
local WINTERLANDS = "3383047161"
local debug = G.debug

local function SourcePath(fn)
    if type(fn) ~= "function" then
        return nil
    end
    local info = debug.getinfo(fn, "S")
    return info and info.source and info.source:gsub("\\", "/") or nil
end

local function FromFile(fn, workshopId, path)
    local source = SourcePath(fn)
    local published = "/workshop-" .. workshopId .. "/" .. path
    local cache = "/" .. workshopId .. "/" .. path
    return source ~= nil and (source:sub(-#published) == published or source:sub(-#cache) == cache)
end

local function FromMod(fn, workshopId)
    local source = SourcePath(fn)
    if not source then
        return false
    end
    return source:find("/workshop-" .. workshopId .. "/", 1, true) ~= nil
        or source:find("/" .. workshopId .. "/", 1, true) ~= nil
end

local function Upvalue(fn, name)
    if type(fn) == "function" then
        local i = 1
        while true do
            local key, value = debug.getupvalue(fn, i)
            if key == nil then
                break
            elseif key == name then
                return value, i
            end
            i = i + 1
        end
    end
    return nil
end

local function HasMethods(tbl, methods)
    if type(tbl) ~= "table" then
        return false
    end
    for _, name in ipairs(methods) do
        if type(tbl[name]) ~= "function" then
            return false
        end
    end
    return true
end

-- Other hooks may sit on top of the one we need. Follow the functions each wrapper keeps
-- and return the match, plus the wrapper and upvalue slot that hold it (nil if outermost).
local function FindWrapped(outer, accept)
    local queue, seen = { { fn = outer } }, {}
    local i = 1
    while queue[i] and i <= 64 do
        local item = queue[i]
        if type(item.fn) == "function" and not seen[item.fn] then
            seen[item.fn] = true
            if accept(item.fn) then
                return item.fn, item.owner, item.index
            end
            local slot = 1
            while true do
                local key, value = debug.getupvalue(item.fn, slot)
                if key == nil then
                    break
                elseif type(value) == "function" then
                    queue[#queue + 1] = { fn = value, owner = item.fn, index = slot }
                end
                slot = slot + 1
            end
        end
        i = i + 1
    end
    return nil
end

local function AnyMod(ids)
    local found = false
    for _, id in ipairs(ids) do
        found = MSF.GetMod(id) ~= nil or found
    end
    return found
end

MSF.FromMod, MSF.FromFile, MSF.FindWrapped, MSF.AnyMod, MSF.Upvalue = FromMod, FromFile, FindWrapped, AnyMod, Upvalue

local function Apply(option, workshopId, install)
    MSF.Install(option, MSF.GetMod(workshopId), install)
end

local function EnableCarefulWalking(self, enabled)
    if enabled then
        self.enabled = true
    elseif self.enabled then
        self.enabled = false
        self.targets = {}
        self:ToggleCareful(false)
        self.inst:StopUpdatingComponent(self)
    end
end

Apply("guard_broom", EPIC, function()
    AddComponentPostInit("carefulwalker", function(component)
        local track = component.TrackTarget
        if component.Enable ~= nil or not HasMethods(component, { "ToggleCareful", "OnUpdate" })
            or type(component.targets) ~= "table" or not FromMod(track, EPIC) then
            MSF.NotFound("guard_broom", component.Enable ~= nil, "EPIC's careful walking")
            return
        end
        component.enabled = true
        component.Enable = EnableCarefulWalking
        component.TrackTarget = function(self, ...)
            if self.enabled then
                return track(self, ...)
            end
        end
        -- EPIC's OnRemoveFromEntity references global 'inst' instead of 'self.inst'.
        local onRemove = component.OnRemoveFromEntity
        local onUneven = FromMod(onRemove, EPIC) and Upvalue(onRemove, "OnUnevenGroundDetected")
        if type(onUneven) ~= "function" then
            MSF.NotFound("guard_broom", onRemove == nil, "EPIC's OnRemoveFromEntity")
            return
        end
        component.OnRemoveFromEntity = function(self)
            if self.inst then
                self.inst:RemoveEventCallback("unevengrounddetected", onUneven)
            end
        end
    end)
end)

Apply("guard_autosort", EPIC, function()
    local path = "imports/standalone/autosort.lua"
    local sort = FindWrapped(G.rawget(G, "sortInventory"), function(fn) return FromFile(fn, EPIC, path) end)
    G.assert(sort, "unexpected sortInventory provider")
    local sortItems, index = Upvalue(sort, "sortItems")
    G.assert(FromFile(sortItems, EPIC, path), "unexpected EPIC sortItems implementation")

    -- Normalize private sort keys and guard missing item names without mutating entities.
    -- If sortItems still fails for any reason, return items intact so EPIC re-gives them.
    MSF.SetUpvalue(sort, index, function(items, bags, offset)
        local bag = type(bags) == "table" and bags[offset]
        local contents = type(bag) == "table" and bag.contents
        local restored
        if type(contents) == "table" then
            for _, key in ipairs(items) do
                local entry = contents[key]
                if type(entry) == "table" then
                    local value = entry.value
                    if type(value) ~= "number" or value ~= value then
                        entry.value = -math.huge
                    end
                    local obj = entry.obj
                    if type(obj) == "table" and type(obj.name) ~= "string" then
                        restored = restored or {}
                        restored[entry] = obj
                        entry.obj = { name = tostring(obj.prefab or obj.name or "") }
                    end
                end
            end
        end
        -- EPIC already detached these items. Keep the complete key list even
        -- if a future sorter changes its input before throwing or returning.
        local work, pending = {}, {}
        for i, key in ipairs(items) do
            work[i], pending[key] = key, true
        end
        local ok, result = G.pcall(sortItems, work, bags, offset)
        if restored then
            for entry, obj in pairs(restored) do
                entry.obj = obj
            end
        end
        if not ok or type(result) ~= "table" or #result ~= #items then
            return items
        end
        for i = 1, #items do
            local key = result[i]
            if not pending[key] then
                return items
            end
            pending[key] = nil
        end
        return result
    end)
end)

Apply("guard_silvan", SILVAN, function(target)
    local postinits = target.postinitfns and target.postinitfns.PrefabPostInitAny
    G.assert(type(postinits) == "table", "missing PrefabPostInitAny")
    local wrapper, callback, index
    for _, candidate in ipairs(postinits) do
        local fn, slot = Upvalue(candidate, "fn")
        if FromFile(fn, SILVAN, "modmain.lua") and type(Upvalue(fn, "axehand")) == "table"
            and type(Upvalue(fn, "spawnsilvanangry")) == "function" then
            G.assert(wrapper == nil, "ambiguous axe equip listener")
            wrapper, callback, index = candidate, fn, slot
        end
    end
    if not wrapper and G.GetModConfigData("CHOP", "workshop-" .. SILVAN) ~= 1 then
        return "Silvan's axe reaction is off"
    end
    G.assert(wrapper, "axe equip listener not found")
    MSF.SetUpvalue(wrapper, index, function(inst)
        local world = G.TheWorld
        if world and world.ismastersim then
            return callback(inst)
        end
    end)
end)

local function IsValidWidget(widget)
    return widget ~= nil and widget.inst ~= nil and widget.inst:IsValid()
end

local function Noop() end
local NOOP_LABEL = { Show = Noop, Hide = Noop }



local function GuardWidgetMethod(tbl, name, stopOnDead, firstChild, secondChild)
    local orig = tbl and tbl[name]
    if type(orig) ~= "function" then
        return
    end
    tbl[name] = function(self, ...)
        if not IsValidWidget(self) then
            if stopOnDead and type(self.StopUpdating) == "function" then
                self:StopUpdating()
            end
            return
        end
        if (firstChild and not IsValidWidget(self[firstChild])) or
            (secondChild and not IsValidWidget(self[secondChild])) then
            return
        end
        return orig(self, ...)
    end
end

local function GuardRawInstanceMethod(inst, name, stopOnDead, requireTarget)
    local orig = G.rawget(inst, name)
    if type(orig) ~= "function" then
        return
    end
    inst[name] = function(self, ...)
        if not IsValidWidget(self) then
            if stopOnDead and type(self.StopUpdating) == "function" then
                self:StopUpdating()
            end
            return
        end
        if requireTarget and self.target == nil then
            return
        end
        return orig(self, ...)
    end
end

-- In these three SGP methods a declined insertion is followed immediately by
-- list[#list]:Hide(). Give just that read a disposable view, then restore
-- the HUD's list before SGP continues (including on errors or nested calls).
local function GuardInsertionCaller(object, method, hudFor)
    local outer = object[method]
    local original = FindWrapped(outer, function(fn) return FromMod(fn, SGP) end)
    if not original then
        MSF.NotFound("guard_sgp_epic", false, method)
        return
    end
    object[method] = function(self, ...)
        local hud = hudFor(self)
        if not hud or not hud.AddTargetIndicator then return outer(self, ...) end
        local add = hud.AddTargetIndicator
        local previous = G.rawget(hud, "AddTargetIndicator")
        local view, real
        local function restore()
            if view and hud.targetindicators == view then hud.targetindicators = real end
            view, real = nil, nil
        end
        hud.AddTargetIndicator = function(h, target, ...)
            restore()
            local count = h.targetindicators and #h.targetindicators or 0
            local result = add(h, target, ...)
            local list = h.targetindicators
            local last = list and list[#list]
            if debug.getinfo(2, "f").func == original and
                (not last or #list <= count or last.target ~= target or not IsValidWidget(last)) then
                real = list
                view = { { Hide = restore } }
                h.targetindicators = view
            end
            return result
        end
        local ok, result = G.pcall(outer, self, ...)
        restore()
        hud.AddTargetIndicator = previous
        if not ok then G.error(result, 0) end
        return result
    end
end
MSF.Install("guard_sgp_epic", MSF.GetMod(SGP) and MSF.GetMod(EPIC), function()
    local TargetIndicator = G.require("widgets/targetindicator")
    G.assert(type(TargetIndicator) == "table", "unexpected widgets/targetindicator")
    local complete = HasMethods(TargetIndicator, { "Show", "Hide", "Kill", "OnUpdate", "UpdatePosition", "PositionArrow",
        "PositionLabel", "GetAvatarAtlas", "OnGainFocus", "OnLoseFocus" })

    if not TargetIndicator._epic_sgp_guarded then
        TargetIndicator._epic_sgp_guarded = true
        GuardWidgetMethod(TargetIndicator, "Show", false)
        GuardWidgetMethod(TargetIndicator, "Hide", false)
        GuardWidgetMethod(TargetIndicator, "Kill", true)
        GuardWidgetMethod(TargetIndicator, "UpdateTarget", false)
        GuardWidgetMethod(TargetIndicator, "UpdatePosition", false, "head", "arrow")
        GuardWidgetMethod(TargetIndicator, "PositionArrow", false, "arrow")
        GuardWidgetMethod(TargetIndicator, "PositionLabel", false, "name_label")
        GuardWidgetMethod(TargetIndicator, "OnMouseButton", false)
        GuardWidgetMethod(TargetIndicator, "OnGainFocus", false, "name_label")
        GuardWidgetMethod(TargetIndicator, "OnLoseFocus", false, "name_label")

        local origOnUpdate = TargetIndicator.OnUpdate
        if type(origOnUpdate) == "function" then
            TargetIndicator.OnUpdate = function(self, ...)
                if not IsValidWidget(self) then
                    if type(self.StopUpdating) == "function" then
                        self:StopUpdating()
                    end
                    return
                end
                if self.target == nil or not IsValidWidget(self.head) or not IsValidWidget(self.headbg)
                    or not IsValidWidget(self.arrow) or not IsValidWidget(self.headframe) or not IsValidWidget(self.name_label) then
                    return
                end
                return origOnUpdate(self, ...)
            end
        end

        local origGetAvatarAtlas = TargetIndicator.GetAvatarAtlas
        if type(origGetAvatarAtlas) == "function" then
            TargetIndicator.GetAvatarAtlas = function(self, ...)
                if not IsValidWidget(self) or self.target == nil then return end
                local savedLabel
                if self ~= nil and self.name_label ~= nil and not IsValidWidget(self.name_label) then
                    savedLabel = self.name_label
                    self.name_label = nil
                end
                local ok, ret = G.pcall(origGetAvatarAtlas, self, ...)
                if savedLabel ~= nil then
                    self.name_label = savedLabel
                end
                if not ok then
                    G.error(ret, 0)
                end
                return ret
            end
        end
    end

    AddClassPostConstruct("widgets/targetindicator", function(self)
        if type(self) ~= "table" or self._epic_sgp_inst_guarded then
            return
        end
        self._epic_sgp_inst_guarded = true
        -- SGP's _ctor sets an instance-level self.Show closure for globalposition_classified.
        GuardRawInstanceMethod(self, "Show", false, false)
        GuardRawInstanceMethod(self, "Hide", false, false)
        GuardRawInstanceMethod(self, "Kill", true, false)
        GuardRawInstanceMethod(self, "OnUpdate", true, true)
        GuardRawInstanceMethod(self, "UpdateTarget", false, false)

        if type(self.name_label) == "table" and not self.name_label._epic_sgp_guarded then
            self.name_label._epic_sgp_guarded = true
            GuardWidgetMethod(self.name_label, "Show", false)
            GuardWidgetMethod(self.name_label, "Hide", false)
            GuardWidgetMethod(self.name_label, "SetString", false)
            GuardWidgetMethod(self.name_label, "SetColour", false)
            GuardWidgetMethod(self.name_label, "SetPosition", false)
        end
    end)

    AddClassPostConstruct("screens/playerhud", function(self)
        if type(self) ~= "table" or self._epic_sgp_guarded then
            return
        end
        self._epic_sgp_guarded = true

        local origAdd = self.AddTargetIndicator
        if type(origAdd) ~= "function" then
            MSF.NotFound("guard_sgp_epic", false, "the HUD's AddTargetIndicator")
        else
            self.AddTargetIndicator = function(hud, target, ...)
                local under = hud and hud.under_root
                local origAddChild = under and under.AddChild
                local previous = under and G.rawget(under, "AddChild")
                if type(origAddChild) == "function" then
                    under.AddChild = function(parent, child, ...)
                        if not IsValidWidget(child) then
                            return child
                        end
                        return origAddChild(parent, child, ...)
                    end
                end
                local ok, ret = G.pcall(origAdd, hud, target, ...)
                if type(origAddChild) == "function" then
                    under.AddChild = previous
                end
                if not ok then
                    G.error(ret, 0)
                end
                return ret
            end
        end

        GuardInsertionCaller(self, "SetMainCharacter", function(hud) return hud end)
        -- Only filter SGP's iteration. The base HUD and other mods must keep
        -- the actual mutable list, including during callbacks from OnUpdate.
        local update = FindWrapped(self.OnUpdate, function(fn) return FromFile(fn, SGP, "modmain.lua") end)
        if update == nil then
            MSF.NotFound("guard_sgp_epic", false, "the HUD's OnUpdate")
        else
            local env = G.getfenv(update)
            local function nextIndicator(list, key)
                local w
                repeat
                    key, w = G.next(list, key)
                until key == nil or IsValidWidget(w) and w.target ~= nil
                if w and not IsValidWidget(w.name_label) then
                    local item = w
                    -- Name and visibility are the only method calls in this loop.
                    -- Bind visibility to its real receiver and forward cache writes.
                    w = G.setmetatable({
                        name_label = NOOP_LABEL,
                        Show = function() return item:Show() end,
                        Hide = function() return item:Hide() end,
                    }, { __index = item, __newindex = item })
                end
                return key, w
            end
            G.setfenv(update, G.setmetatable({ pairs = function(list)
                if list == self.targetindicators then return nextIndicator, list end
                return env.pairs(list)
            end }, { __index = env }))
        end
    end)

    AddComponentPostInit("globalpositions", function(component)
        if type(component) ~= "table" or component._epic_sgp_guarded then
            return
        end
        component._epic_sgp_guarded = true

        local function playerHud() return G.ThePlayer and G.ThePlayer.HUD end
        GuardInsertionCaller(component, "AddServerEntity", playerHud)
        GuardInsertionCaller(component, "AddClientEntity", playerHud)
        local portrait, owner, index = FindWrapped(component.UpdatePortrait, function(fn)
            return FromFile(fn, SGP, "scripts/components/globalpositions.lua")
        end)
        local Image = Upvalue(portrait, "Image")
        if not Image then
            MSF.NotFound("guard_sgp_epic", false, "UpdatePortrait")
        else
            -- Use SGP's image constructor and its dynamic avatar/ghost methods.
            -- Check each child at the point of use, even a newly attached image.
            local function update(self, target)
                local hud = playerHud()
                if not (hud and hud.targetindicators) then return end
                for _, indicator in pairs(hud.targetindicators) do
                    if indicator.target == target and IsValidWidget(indicator) and IsValidWidget(indicator.icon) then
                        if IsValidWidget(indicator.head) then indicator.head:Kill() end
                        indicator.head = indicator.icon:AddChild(Image(indicator:GetAvatarAtlas(),
                            indicator:GetAvatar(), "avatar_unknown.tex"))
                        if IsValidWidget(indicator.headbg) then indicator.headbg:Kill() end
                        indicator.headbg = indicator.icon:AddChild(Image("images/avatars.xml",
                            indicator:IsGhost() and "avatar_ghost_bg.tex" or "avatar_bg.tex"))
                        if IsValidWidget(indicator.headbg) then indicator.headbg:MoveToBack() end
                    end
                end
            end
            if owner then
                MSF.SetUpvalue(owner, index, update)
            else
                component.UpdatePortrait = update
            end
        end
    end)
    G.assert(complete, "the target indicator widget changed")
end)

local function BrightmaceTargetFn()
    local player = G.ThePlayer
    if player ~= nil and player.entity ~= nil then
        return G.Vector3(player.entity:LocalToWorldSpace(6.5, 0, 0))
    end
end

local function BrightmaceMouseTargetFn(inst, mousepos)
    if mousepos ~= nil then
        local x, y, z = inst.Transform:GetWorldPosition()
        local dx = mousepos.x - x
        local dz = mousepos.z - z
        local l = dx * dx + dz * dz
        if l <= 0 then
            return inst.components.reticule and inst.components.reticule.targetpos or nil
        end
        l = 6.5 / math.sqrt(l)
        return G.Vector3(x + dx * l, 0, z + dz * l)
    end
end

local function BrightmaceUpdateFn(inst, pos, reticule)
    local x, y, z = inst.Transform:GetWorldPosition()
    reticule.Transform:SetPosition(x, 0, z)
    local rot = -math.atan2(pos.z - z, pos.x - x) / G.DEGREES
    reticule.Transform:SetRotation(rot)
end

Apply("guard_brightmace_netvar", LC, function()
    MSF.ExpectPrefab("guard_brightmace_netvar", "brightmace")
    AddPrefabPostInit("brightmace", function(inst)
        local world = G.TheWorld
        if not world or world.ismastersim then
            return
        end
        if inst.components.aoetargeting ~= nil or not inst:HasTag("aoeweapon_leap") then
            MSF.NotFound("guard_brightmace_netvar", inst.components.aoetargeting ~= nil, "Brightmace")
            return
        end
        inst:AddComponent("aoetargeting")
        local aoe = inst.components.aoetargeting
        if not HasMethods(aoe, { "SetRange" }) or type(aoe.reticule) ~= "table" then
            MSF.NotFound("guard_brightmace_netvar", false, "the game's aoetargeting")
            return
        end
        aoe:SetRange(6.5)
        aoe.reticule.reticuleprefab = "reticulearc"
        aoe.reticule.pingprefab = "reticulearcping"
        aoe.reticule.targetfn = BrightmaceTargetFn
        aoe.reticule.mousetargetfn = BrightmaceMouseTargetFn
        aoe.reticule.updatepositionfn = BrightmaceUpdateFn
        aoe.reticule.mouseenabled = true
        aoe.reticule.ease = true
    end)
end)

local function GauntletOwner(ent)
    local owner = ent and ent.entity and ent.entity:GetParent() or nil
    if owner ~= nil and owner:IsValid() then
        return owner
    end
    return nil
end

local function GauntletAngleFn(ent)
    local owner = GauntletOwner(ent)
    return owner ~= nil and owner.Transform ~= nil and owner.Transform:GetRotation() or 0
end

local function GauntletSpeedFn()
    local world = G.TheWorld
    return world and world.state and world.state.gustspeed or 0
end

local function GauntletCanWhirlFn(ent)
    return GauntletOwner(ent) ~= nil
end

Apply("guard_gauntlet_netvar", CE, function()
    MSF.ExpectPrefab("guard_gauntlet_netvar", "neon_hacker_gauntlet")
    local function AddWhirlwind(inst)
        local world = G.TheWorld
        if not world or world.ismastersim then
            return
        end
        if inst.components.whirlwind ~= nil then
            if not inst._msf_whirlwind then
                MSF.NotFound("guard_gauntlet_netvar", true, "the gauntlet")
            end
            return
        end
        inst._msf_whirlwind = true
        inst:AddComponent("whirlwind")
        local ww = inst.components.whirlwind
        if ww ~= nil then
            ww.radius = 5
            if type(ww.SetAngleFn) == "function" then
                ww:SetAngleFn(GauntletAngleFn)
            end
            if type(ww.SetSpeedFn) == "function" then
                ww:SetSpeedFn(GauntletSpeedFn)
            end
            if type(ww.SetCanWhirlFn) == "function" then
                ww:SetCanWhirlFn(GauntletCanWhirlFn)
            end
        end
    end
    -- Content Expansion only stores this prefab in GLOBAL.Prefabs. It never goes through
    -- RegisterPrefabs, so the game runs no AddPrefabPostInit for it: wrap its constructor too.
    local prefab = G.Prefabs and G.Prefabs.neon_hacker_gauntlet
    if prefab and type(prefab.fn) == "function" then
        local construct = prefab.fn
        prefab.fn = function(...)
            local inst = construct(...)
            if inst ~= nil then
                AddWhirlwind(inst)
            end
            return inst
        end
    end
    AddPrefabPostInit("neon_hacker_gauntlet", AddWhirlwind)
end)

Apply("guard_gingerbreadwarg_netvar", CE, function(ce)
    -- Since 1.0.1.21 only the warg that Content Expansion lets players fish has that light, whatever the Winter's Feast
    -- option says. It makes the net_events after the warg appears and on the server alone, so the clients read its other
    -- network variables shifted. Run its own setup for every gingerbread warg as it is made, on both sides.
    local combat = G.rawget(G, "CE_ApplyReinforcedGingerbreadWargCombat")
    if type(combat) == "function" and FromFile(combat, CE, "scripts/prefabs/gingerbread_warg.lua") then
        local monitor = Upvalue(combat, "StartPhase3LightMonitor")
        local setup = monitor and Upvalue(monitor, "SetupPhase3LightNet")
        G.assert(type(setup) == "function", "Content Expansion's Gingerbread Warg lighting not found")
        AddPrefabPostInit("gingerbreadwarg", setup)
        return
    end
    if G.GetModConfigData("winterfeast", "workshop-" .. CE) ~= 0 then
        return "Content Expansion's Winter's Feast option is off"
    end
    -- Dirty events can arrive before the first client tick. Run CE's own
    -- lighting-listener setup at spawn, preserving both original callbacks.
    local prefabs = ce.postinitfns and ce.postinitfns.PrefabPostInit
    local found = false
    for i, init in ipairs(prefabs and prefabs.gingerbreadwarg or {}) do
        if FromFile(init, CE, "scripts/prefabs/gingerbread_warg.lua")
            and type(Upvalue(init, "ClientResetLight")) == "function" then
            found = true
            prefabs.gingerbreadwarg[i] = function(inst)
                if G.TheWorld.ismastersim then return init(inst) end
                local schedule, previous = inst.DoTaskInTime, G.rawget(inst, "DoTaskInTime")
                inst.DoTaskInTime = function(entity, delay, task, ...)
                    if delay == 0 and type(Upvalue(task, "ClientResetLight")) == "function" then
                        return task(entity, ...)
                    end
                    return schedule(entity, delay, task, ...)
                end
                local ok, result = G.pcall(init, inst)
                inst.DoTaskInTime = previous
                if not ok then G.error(result, 0) end
                return result
            end
        end
    end
    AddPrefabPostInit("gingerbreadwarg", function(inst)
        if not (inst and inst.GUID) then
            return
        end
        if inst._phase3light == nil then
            inst._phase3light = G.net_event(inst.GUID, "gingerbread._phase3light")
        end
        if inst._phase3lightreset == nil then
            inst._phase3lightreset = G.net_event(inst.GUID, "gingerbread._phase3lightreset")
        end
    end)
    G.assert(found, "Content Expansion's Gingerbread Warg lighting not found")
end)

-- In DST's C++ runtime, calling debug.traceback() reports a fatal error to the engine
-- even when xpcall absorbs the exception. Prefer DST's pure-Lua debugstack() when present,
-- falling back to debug.traceback() only in standalone Lua 5.1 environments without debugstack.
local function CaptureTraceback(err)
    if type(G.rawget(G, "debugstack")) == "function" then
        return tostring(err) .. "\n" .. G.debugstack(3)
    elseif type(debug.traceback) == "function" then
        return debug.traceback(tostring(err), 2)
    end
    return err
end
MSF.CaptureTraceback = CaptureTraceback

Apply("guard_pond_oceantrawler", POND_OCEANTREE, function(pot)
    local prefabs = pot.postinitfns and pot.postinitfns.PrefabPostInit
    local list = prefabs and prefabs.ocean_trawler
    G.assert(type(list) == "table", "missing ocean_trawler PrefabPostInit")
    local found = 0
    for i, init in ipairs(list) do
        if FromFile(init, POND_OCEANTREE, "modmain.lua") then
            found = found + 1
            list[i] = function(inst)
                local ret = init(inst)
                local world = G.TheWorld
                if not (world and world.ismastersim) then
                    return ret
                end
                local potOnLoad = inst.OnLoad
                if not FromFile(potOnLoad, POND_OCEANTREE, "modmain.lua") then
                    MSF.NotFound("guard_pond_oceantrawler", not FromMod(potOnLoad, POND_OCEANTREE), "the trawler's OnLoad")
                    return ret
                end
                inst.OnLoad = function(ent, data, ...)
                    local delayed = false
                    local schedule, previous = ent.DoTaskInTime, G.rawget(ent, "DoTaskInTime")
                    ent.DoTaskInTime = function(target, delay, task, ...)
                        if target == ent and delay == 0.5 and FromFile(task, POND_OCEANTREE, "modmain.lua") then
                            local origTask = task
                            delayed = true
                            task = function(e, ...)
                                if not (e and e:IsValid()) or e:HasTag("burnt") then
                                    return
                                end
                                local comps = e.components
                                if comps == nil or comps.container == nil or comps.oceantrawler == nil then
                                    return
                                end
                                return origTask(e, ...)
                            end
                        end
                        return schedule(target, delay, task, ...)
                    end
                    local args = { ... }
                    local argc = G.select("#", ...)
                    local r1, r2, r3
                    local ok, tracedErr = G.xpcall(function()
                        r1, r2, r3 = potOnLoad(ent, data, G.unpack(args, 1, argc))
                    end, CaptureTraceback)
                    ent.DoTaskInTime = previous
                    if not ok then
                        G.error(tracedErr, 0)
                    elseif data and data.pond_trawler and not delayed then
                        MSF.NotFound("guard_pond_oceantrawler", false, "the delayed task of the trawler's OnLoad")
                    end
                    return r1, r2, r3
                end
                return ret
            end
        end
    end
    G.assert(found > 0, "Pond OceanTree ocean_trawler postinit not found")
end)

-- Current builds send ordinary attacks (DoAttack, DoAreaAttack, reflected and redirected
-- damage) straight to Combat:GetAttacked_Internal. Mods that still hook Combat:GetAttacked
-- are skipped there, so their armor, dodge and resistance rules never run.
-- Run that hook chain once for such hits, then finish on the original internal path.
-- Cherry Forest, Better Willow, and Mountain and Sea (release and beta); Legion 7.7.3 moved to GetAttacked_Internal.
local HOOKED_ATTACK_MODS = { UM, WINTERLANDS, CE, EPIC, "1289779251", "3543987613", "3046680574", "3702416703" }

local function InstallAttackBridge()
    local combat = G.require("components/combat")
    G.assert(HasMethods(combat, { "GetAttacked", "GetAttacked_Internal" }), "unexpected combat interface")

    local baseGame = G.setmetatable({}, { __mode = "k" })
    local function IsBaseGame(fn)
        local known = baseGame[fn]
        if known == nil then
            local source = SourcePath(fn)
            known = source ~= nil and source:gsub("^@", "") == "scripts/components/combat.lua"
            baseGame[fn] = known
        end
        return known
    end
    local function Pack(...)
        return { n = G.select("#", ...), ... }
    end
    -- Another mod may catch an error raised during a hit (Content Expansion does), and the creature lives on: the caller
    -- undoes what it changed and then raises the error again, with the place where it happened.
    local function Run(fn, ...)
        local args, ret = Pack(...), nil
        local ok, err = G.xpcall(function()
            ret = Pack(fn(G.unpack(args, 1, args.n)))
        end, MSF.CaptureTraceback)
        return ok, ok and ret or err
    end

    AddComponentPostInit("combat", function(self)
        local internal = self.GetAttacked_Internal
        -- A local copy and the Workshop copy may both be enabled; bridge each hit only once.
        if self._msf_attack_bridge then
            MSF.Report("guard_attack_hooks", MSF.NOT_NEEDED, "another copy of this mod is already on")
            return
        end
        self._msf_attack_bridge = true
        self.GetAttacked_Internal = function(self, attacker, damage, weapon, stimuli, spdamage, from_doattack, ...)
            local hooks = self.GetAttacked
            if not from_doattack or damage == nil or type(hooks) ~= "function" or IsBaseGame(hooks) then
                return internal(self, attacker, damage, weapon, stimuli, spdamage, from_doattack, ...)
            end

            -- Ask redirectdamagefn once per hit: parries and worm segments act inside it.
            -- A redirected hit belongs to its receiver, whose own hooks run on the redirected call.
            local redirect, once, receiver = self.redirectdamagefn, nil, nil
            if redirect ~= nil then
                receiver = redirect(self.inst, attacker, damage, weapon, stimuli, spdamage)
                -- Another kind of hit by the same attacker, such as a shock that comes with the blow, is asked about again.
                once = function(inst, who, dmg, wpn, stim, ...)
                    if who == attacker and stim == stimuli then
                        return receiver
                    end
                    return redirect(inst, who, dmg, wpn, stim, ...)
                end
                self.redirectdamagefn = once
            end
            local function Release()
                -- Dismounting or ending the parry during the hit already replaced it.
                if once ~= nil and self.redirectdamagefn == once then
                    self.redirectdamagefn = redirect
                end
            end
            if receiver ~= nil then
                local ok, ret = Run(internal, self, attacker, damage, weapon, stimuli, spdamage, from_doattack, ...)
                Release()
                if not ok then
                    G.error(ret, 0)
                end
                return G.unpack(ret, 1, ret.n)
            end

            -- The base GetAttacked ends in self:GetAttacked_Internal. Answer that one call with
            -- the inner path, so wrappers added after this one do not run twice for a hit.
            local previous = G.rawget(self, "GetAttacked_Internal")
            local extra = Pack(...)
            local pending, result = true, nil
            local function finish(target, ...)
                local who, dmg, wpn, stim, spdmg, direct = ...
                -- The closing call comes from the base GetAttacked, which never sets from_doattack.
                if not pending or direct or target ~= self then
                    return previous(target, ...)
                end
                pending = false
                -- Hooks written before planar damage drop this argument by accident.
                if spdmg == nil and stim == stimuli then
                    spdmg = spdamage
                end
                result = Pack(internal(self, who, dmg, wpn, stim, spdmg, from_doattack, G.unpack(extra, 1, extra.n)))
                return G.unpack(result, 1, result.n)
            end
            self.GetAttacked_Internal = finish

            local ok, hooked = Run(hooks, self, attacker, damage, weapon, stimuli, spdamage)
            pending = false
            Release()
            if G.rawget(self, "GetAttacked_Internal") == finish then
                self.GetAttacked_Internal = previous
            end
            if not ok then
                G.error(hooked, 0)
            end
            -- The base GetAttacked returns nothing; keep the real "not blocked" result.
            result = result or hooked
            return G.unpack(result, 1, result.n)
        end
    end)
end

MSF.Install("guard_attack_hooks", AnyMod(HOOKED_ATTACK_MODS), InstallAttackBridge)

-- Content Expansion's "bosses ignore each other" option replaces DoAreaAttack and drops
-- the planar half of CalcDamage. Run the game's version with the same boss filter.
Apply("guard_ce_area_planar", CE, function()
    if G.GetModConfigData("bossattack", "workshop-" .. CE) ~= 0 then
        return "Content Expansion's Boss Aggro Mechanics option is off"
    end
    local combat = G.require("components/combat")
    G.assert(HasMethods(combat, { "DoAreaAttack" }), "unexpected combat interface")
    local function area(self, target, range, weapon, validfn, stimuli, excludetags, ...)
        local shielded = 0
        local function filter(ent, inst, ...)
            if validfn ~= nil and not validfn(ent, inst, ...) then
                return false
            end
            if ent:HasTag("epic") and self.inst:HasTag("epic") then
                shielded = shielded + 1
                G.SpawnPrefab("stalker_shield").Transform:SetPosition(ent.Transform:GetWorldPosition())
                return false
            end
            return true
        end
        return combat.DoAreaAttack(self, target, range, weapon, filter, stimuli, excludetags, ...) + shielded
    end
    AddComponentPostInit("combat", function(self)
        local replaced, owner, index = FindWrapped(G.rawget(self, "DoAreaAttack"), function(fn)
            return FromFile(fn, CE, "scripts/prefabs/boss_modification.lua")
        end)
        if not replaced then
            MSF.NotFound("guard_ce_area_planar", G.rawget(self, "DoAreaAttack") == nil, "Content Expansion's DoAreaAttack")
            return
        end
        if owner then
            G.debug.setupvalue(owner, index, area) -- one for all creatures, kept by this function
        else
            self.DoAreaAttack = area
        end
    end)
end)

-- Warly Rework wraps Debuffable:AddDebuff without its fourth argument (buffer).
Apply("guard_warly_debuff", WARLY, function()
    AddComponentPostInit("debuffable", function(self)
        local lossy, owner, slot = FindWrapped(self.AddDebuff, function(fn)
            return FromMod(fn, WARLY) and type(Upvalue(fn, "Old_AddDebuff")) == "function"
        end)
        if not lossy then
            MSF.NotFound("guard_warly_debuff", G.rawget(self, "AddDebuff") == nil, "Warly Rework's AddDebuff")
            return
        end
        local inner, index = Upvalue(lossy, "Old_AddDebuff")
        local buffer
        MSF.SetUpvalue(lossy, index, function(target, name, prefab, data)
            return inner(target, name, prefab, data, buffer)
        end, self)
        local function forward(target, name, prefab, data, value)
            -- One debuff can add or remove another, so restore the outer call's value.
            local previous = buffer
            buffer = value
            local ok, result = G.pcall(lossy, target, name, prefab, data, value)
            buffer = previous
            if not ok then
                G.error(result, 0)
            end
            return result
        end
        if owner then
            MSF.SetUpvalue(owner, slot, forward, self)
        else
            self.AddDebuff = forward
        end
    end)
end)

-- Uncompromising Mode wraps Builder:RemoveIngredients without "discounted", so the
-- Construction Amulet loses a use on recipes it did not discount.
Apply("guard_um_amulet", UM, function()
    AddComponentPostInit("builder", function(self)
        local remove = self.RemoveIngredients
        if type(remove) ~= "function" then
            MSF.NotFound("guard_um_amulet", false, "RemoveIngredients")
            return
        end
        self.RemoveIngredients = function(self, ingredients, recname, discounted, ...)
            local inst = self.inst
            local push, previous = inst.PushEvent, G.rawget(inst, "PushEvent")
            local function forward(target, event, data, ...)
                if target == inst and event == "consumeingredients" and type(data) == "table" and data.discounted == nil then
                    data.discounted = discounted
                end
                return push(target, event, data, ...)
            end
            inst.PushEvent = forward
            local result = remove(self, ingredients, recname, discounted, ...)
            if G.rawget(inst, "PushEvent") == forward then
                inst.PushEvent = previous
            end
            return result
        end
    end)
end)

-- EPIC drops these vanilla prefab files (and the canvas recipe) even when other mods use them.
-- Asset_Removal modes 0 to 2 all run that list; 3 and above strip far more on purpose.
local CANVAS_USERS = { HOF, CE, WINTERLANDS, UM }

local function EpicDropsVanillaItems()
    local mode = G.GetModConfigData("Asset_Removal", "workshop-" .. EPIC)
    G.assert(type(mode) == "number", "EPIC's Asset_Removal option not found")
    return mode >= 0 and mode < 3
end
local NOT_DROPPED = "EPIC's Asset_Removal option does not remove it, or removes far more on purpose"

local function RestorePrefabFile(name)
    if not G.table.contains(G.PREFABFILES, name) then
        G.table.insert(G.PREFABFILES, name)
    end
end

Apply("restore_malbatross_weave", EPIC, function()
    if not AnyMod(CANVAS_USERS) then
        return "no enabled mod uses it"
    elseif not EpicDropsVanillaItems() then
        return NOT_DROPPED
    end
    local weave = "malbatross_feathered_weave"
    RestorePrefabFile(weave)
    if G.AllRecipes[weave] == nil then
        AddRecipe2(weave, { G.Ingredient("malbatross_feather", 6), G.Ingredient("silk", 1) },
            G.TECH.SCIENCE_TWO, nil, { "REFINE" })
        RemoveRecipeFromFilter(weave, "MODS")
    end
end)

-- The mod that uses the rod supplies its recipe and unlock. Restore only the prefab it crafts.
Apply("restore_diviningrod", EPIC, function()
    local rod = G.AllRecipes.diviningrod
    if rod == nil or rod.product ~= "diviningrod" then
        return "no enabled mod has a recipe for it"
    elseif not EpicDropsVanillaItems() then
        return NOT_DROPPED
    end
    RestorePrefabFile("diviningrod")
    AddRecipeToFilter("diviningrod", "WEAPONS")
end)

modimport("runtime/research_no_recipe.lua")
modimport("runtime/pond_throw.lua")
modimport("runtime/corruption_cloud.lua")
modimport("runtime/corruption_save.lua")
modimport("runtime/corruption_crashes.lua")
modimport("runtime/ia_bioluminescence.lua")
modimport("runtime/ce_ripplescarf.lua")
modimport("runtime/antlion_leaves.lua")
modimport("runtime/winterlands_ice.lua")
modimport("runtime/ce_rooms.lua")
modimport("runtime/ce_labs.lua")
modimport("runtime/ce_retrofit.lua")
modimport("runtime/ce_locator.lua")
modimport("runtime/jellyfish_lights.lua")
modimport("runtime/mod_lookup.lua")
