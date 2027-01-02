# Mod Stability Fixes

Runtime fixes for Don't Starve Together mods that crash or lose effects, alone or in combination. Workshop: https://steamcommunity.com/sharedfiles/filedetails/?id=3856868471

The fixes are in [modmain.lua](modmain.lua) and [runtime](runtime). Each one is a separate block or file with its own option, and it runs only when its target mod is enabled. If the target code no longer has the expected shape, the fix is not applied: the log says "target not found", and the server says so once in the chat when an admin is online.

## For mod authors

| Mod | Option | What is wrong | Native fix |
|---|---|---|---|
| Uncompromising Mode, Cherry Forest, The Winterlands, Legion, Better Willow, Content Expansion, EPIC | `guard_attack_hooks` | Current builds send ordinary attacks straight to `Combat:GetAttacked_Internal`, so hooks on `Combat:GetAttacked` do not run for them | Hook `Combat:GetAttacked_Internal` instead of `Combat:GetAttacked`, which already ends in it. Hooking both applies the effect twice |
| Content Expansion | `guard_ce_area_planar` | The `DoAreaAttack` replacement drops the planar half of `CalcDamage` | Pass a filter to the original function instead of replacing it |
| Content Expansion | `guard_gauntlet_netvar` | Neon Hacker Gauntlet adds `whirlwind` on the server only, which shifts the client's netvars | Add the component on both sides |
| Content Expansion | `guard_gingerbreadwarg_netvar` | The phase 3 lighting net events are created late; in 1.0.1.21, the one that you can fish gets network variables on the server only | Create them in the constructor, on both sides |
| The Lunar Corruption | `guard_brightmace_netvar` | Brightmace adds `aoetargeting` on the server only | Add it before the `ismastersim` check |
| The Lunar Corruption, up to 1.32.5 | `guard_corruption_crashes` | Names used where they do not exist: `inst` when the owner of a white gem's light leaves, the beard of a corrupted beefalo revived with the Gloom Bell, `CORRUPT_MOON_COLOUR` under the Nightberry's vision, and `inst` instead of `self.inst` in `SuperForm:BreakNearby`, when the user of a rainbow gem comes near a tree or a boulder | Declare each local above its first use, call `lightinst.Remove`, and check for nil |
| The Lunar Corruption 1.32 and 1.32.1 | `guard_corruption_save` | The world component was renamed, so older worlds lose their progress; the Lunar Infuser comes only once | Read the old `corruption` entry in the world's `SetPersistData`; reset the infuser's flag |
| Warly Rework | `guard_warly_debuff` | The `Debuffable:AddDebuff` wrapper drops the fourth argument (`buffer`) | Forward every argument |
| Uncompromising Mode | `guard_um_amulet` | The `Builder:RemoveIngredients` wrapper drops `discounted` | Forward every argument |
| EPIC | `restore_malbatross_weave`, `restore_diviningrod` | Prefabs that other mods use are removed | Keep them when another mod has a recipe for them |
| EPIC | `guard_autosort`, `guard_broom` | Sorting fails on weapons whose damage is a function; `OnRemoveFromEntity` uses a global `inst` | See the matching blocks |
| Smooth Global Positions | `guard_sgp_epic` | Target indicators removed by another mod are still used | Check `inst:IsValid()` and the widget before use |
| Silvan | `guard_silvan` | The axe reaction also runs on clients | Check `TheWorld.ismastersim` |
| Pond OceanTree | `guard_pond_oceantrawler` | `OnLoad` assumes components that a burnt trawler no longer has | Check for nil |
| Pond OceanTree | `guard_pond_throw` | Its copy of `heavythrower.lua` replaces the one from Heavy, But Throwable, and `ThrowAt` reads `item.components.submersible` without checking for nil | Check for nil |
| Island Adventures - Core, Content Expansion, Desolation Forest | `guard_research_no_recipe` | They call `Builder:ActivateCurrentResearchMachine()` without the recipe, and a crafting station, or The Winterlands' Ursa Major, reads `recipe.name` | Pass the recipe: `ActivateCurrentResearchMachine(recipe)` |
| Content Expansion | `guard_ce_rooms` | Every tile query first looks for the mod's special rooms, also inside the map, where there are none. With many queries (Island Adventures' monsoon puddles) the server lags | Return early for points inside the map |
| Content Expansion | `guard_ce_locator` | While a player holds a laboratory locator, the server walks through every entity at every tick | Look the marker up by its tag, or keep a reference to it |
| Content Expansion | `guard_ce_labs` | Moving a laboratory in an update clears everything of the listed prefabs around the old one, player buildings and natural ponds included. Since 1.0.1.21, `ClearOrphanLabSites` also clears laboratories that are in use: their markers are `CLASSIFIED`, so `FindEntities` never returns them. Flowers, drawings and items on the tables go with the old tables | Remove only the pieces at the positions of the layout, keep a list of the markers, and drop what is on a table before removing it |
| Content Expansion 1.0.1.21 and later | `guard_ce_retrofit` | The islands added to existing worlds delete everything in the sea where they go | Accept a place only when nothing there can belong to a player |
| Content Expansion | `guard_ce_ripplescarf` | The Ripple Scarf pushes `itemget` and `itemlose` without data, and other listeners read `data` | Call the update directly instead of pushing the event |
| Content Expansion, Beneath the World Below | `guard_antlion_leaves` | The beaten Antlion has no `health` component and still pushes `death` when she leaves. The treasure bag listener expects the component | Check for nil in the listener |
| The Winterlands | `guard_winterlands_ice` | Freezing or breaking ice destroys everything in the sea it does not know: boats, chests, nets with items | Spare structures, boats and containers with items |
| Island Adventures - Shipwrecked | `guard_ia_bioluminescence` | `bioluminescence_spawner` keeps its own data in `inst.children`, a field that the engine walks through on removal | Use another field name |
| Island Adventures - Shipwrecked, Heap of Foods | `guard_jellyfish_lights` | Rainbow jellyfish change the color of their light 30 times a second, also while asleep | Stop the task on `entitysleep` and start it again on `entitywake` |
| The Lunar Corruption | `guard_corruption_cloud` | Clients spawn effects whose invisible half (`RestartFx` in `prefabs/fx.lua`) only the server clears, so they pile up on each client | Remove that half on the client too |
| Any list of mods | `guard_mod_lookup` | The game looks for a mod in its list from the start, once per enabled mod, whenever an entity or component is created | Not a mod defect: the fix remembers the position of each mod |

If your mod carries one of these three fixes, use the same mark so that only the first one installs: skip when `rawget(target, mark)` is true, otherwise `rawset(target, mark, true)`.

| Mark | Target |
|---|---|
| `compat_guarded_pond_throw` | the `components/heavythrower` class |
| `compat_guarded_research_no_recipe` | each `builder` component |
| `compat_guarded_corruption_cloud` | each protected prefab in `Prefabs`, on the player's computer only |

To replace a local function inside another mod, keep a reference to the new function. In Lua 5.1, the garbage collector can throw away a function set with `debug.setupvalue` when several functions share the variable. `MSF.SetUpvalue` in [modmain.lua](modmain.lua) does this.

## License

[MIT](LICENSE). Anyone may use, change and distribute this code, including inside other mods, as long as the copyright and license notice stays with it.

The three Brightmace reticule functions and the eye flames of the corrupted beefalo follow The Lunar Corruption's own code, and the license does not cover them.

The Workshop item also contains icons and a preview image, which are left out of this repository.

Fan project, not affiliated with Klei or with the authors of the supported mods.
