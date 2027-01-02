-- The rainbow jellyfish of Island Adventures - Shipwrecked change the colour of their light forever, 30 times a second,
-- also when no player is near and by day, with the light off. A world with 963 of them spent about 3% of the server's
-- time on that. Pause the colours of a jellyfish that is asleep, and go on when a player comes near.
-- Only the colours: the fades that switch the light on and off still end by themselves.
-- (Heap of Foods 8.4-B already stops SwapColor while asleep on the server.)
local G = GLOBAL
local FIX = "guard_jellyfish_lights"
local SW = "1467214795"
local PREFAB = "rainbowjellyfish_planted"

local function PauseWhenAsleep(inst)
    if not G.TheWorld.ismastersim then
        return
    end
    local tweener = inst.components.lighttweener
    if tweener == nil then
        MSF.NotFound(FIX, false, "the light of " .. tostring(inst.prefab))
        return
    end
    local start, paused = tweener.StartTween, false
    -- Each colour lasts 4 seconds and then starts the next one here, so a jellyfish that falls asleep pauses soon after.
    tweener.StartTween = function(self, light, radius, intensity, falloff, colour, ...)
        paused = false
        start(self, light, radius, intensity, falloff, colour, ...)
        if colour ~= nil and radius == nil and intensity == nil and falloff == nil and self.tweening and inst:IsAsleep() then
            paused = true
            inst:StopUpdatingComponent(self)
        end
    end
    inst:ListenForEvent("entitywake", function()
        if paused then
            paused = false
            if tweener.tweening then
                inst:StartUpdatingComponent(tweener)
            end
        end
    end)
end

MSF.Install(FIX, MSF.GetMod(SW), function()
    MSF.ExpectPrefab(FIX, PREFAB)
    AddPrefabPostInit(PREFAB, PauseWhenAsleep)
end)
