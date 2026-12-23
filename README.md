# Mod Stability Fixes

Runtime fixes for Don't Starve Together mods that crash or lose effects, alone or in combination. Workshop: https://steamcommunity.com/sharedfiles/filedetails/?id=3856868471

The fixes are in [modmain.lua](modmain.lua) and [runtime](runtime). Each one is a separate block or file with its own option, and it runs only when its target mod is enabled. If the target code no longer has the expected shape, the fix is not applied: the log says "target not found", and the server says so once in the chat when an admin is online.

## For mod authors

| Mod | Option | What is wrong | Native fix |
|---|---|---|---|
| Uncompromising Mode, Cherry Forest, The Winterlands, Legion, Better Willow, Content Expansion, EPIC | `guard_attack_hooks` | Current builds send ordinary attacks straight to `Combat:GetAttacked_Internal`, so hooks on `Combat:GetAttacked` do not run for them | Hook `Combat:GetAttacked_Internal` instead of `Combat:GetAttacked`, which already ends in it. Hooking both applies the effect twice |
| Content Expansion | `guard_ce_area_planar` | The `DoAreaAttack` replacement drops the planar half of `CalcDamage` | Pass a filter to the original function instead of replacing it |
| Content Expansion | `guard_gauntlet_netvar` | Neon Hacker Gauntlet adds `whirlwind` on the server only, which shifts the client's netvars | Add the component on both sides |
| Content Expansion | `guard_gingerbreadwarg_netvar` | The phase 3 lighting net events are created late | Create them in the constructor, on both sides |
| The Lunar Corruption | `guard_brightmace_netvar` | Brightmace adds `aoetargeting` on the server only | Add it before the `ismastersim` check |
| The Lunar Corruption | `guard_king_cane` | Its world `corruption` component shares the name of the game's component | Rename the component |
| Warly Rework | `guard_warly_debuff` | The `Debuffable:AddDebuff` wrapper drops the fourth argument (`buffer`) | Forward every argument |
| Uncompromising Mode | `guard_um_amulet` | The `Builder:RemoveIngredients` wrapper drops `discounted` | Forward every argument |
| EPIC | `restore_malbatross_weave`, `restore_diviningrod` | Prefabs that other mods use are removed | Keep them when another mod has a recipe for them |
| EPIC | `guard_autosort`, `guard_broom` | Sorting fails on weapons whose damage is a function; `OnRemoveFromEntity` uses a global `inst` | See the matching blocks |
| Smooth Global Positions | `guard_sgp_epic` | Target indicators removed by another mod are still used | Check `inst:IsValid()` and the widget before use |
| Silvan | `guard_silvan` | The axe reaction also runs on clients | Check `TheWorld.ismastersim` |
| Heap of Foods, up to 8.1-B | `guard_hof_sharkboi` | `OnLoad` uses `inst.components.trader` while it is nil | Check for nil |
| Pond OceanTree | `guard_pond_oceantrawler` | `OnLoad` assumes components that a burnt trawler no longer has | Check for nil |
| Pond OceanTree | `guard_pond_throw` | Its copy of `heavythrower.lua` replaces the one from Heavy, But Throwable, and `ThrowAt` reads `item.components.submersible` without checking for nil | Check for nil |
| Island Adventures - Core, Content Expansion, Desolation Forest | `guard_research_no_recipe` | They call `Builder:ActivateCurrentResearchMachine()` without the recipe, and a crafting station, or The Winterlands' Ursa Major, reads `recipe.name` | Pass the recipe: `ActivateCurrentResearchMachine(recipe)` |

If your mod carries one of the last two fixes, use the same mark so that only the first one installs: skip when `rawget(target, mark)` is true, otherwise `rawset(target, mark, true)`. The marks are `compat_guarded_pond_throw`, on the `components/heavythrower` class, and `compat_guarded_research_no_recipe`, on each `builder` component.

## License

[MIT](LICENSE). Anyone may use, change and distribute this code, including inside other mods, as long as the copyright and license notice stays with it.

The three Brightmace reticule functions follow The Lunar Corruption's own code, and the license does not cover them.

The Workshop item also contains icons and a preview image, which are left out of this repository.

Fan project, not affiliated with Klei or with the authors of the supported mods.
