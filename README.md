# Mod Stability Fixes

Runtime fixes for Don't Starve Together mods that crash or lose effects, alone or in combination. Workshop: https://steamcommunity.com/sharedfiles/filedetails/?id=3856868471

Everything is in [modmain.lua](modmain.lua). Each fix is a separate block with its own option, and it runs only when its target mod is enabled. If the target code no longer has the expected shape, the fix is skipped and the log says so.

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
| Heap of Foods | `guard_hof_sharkboi` | `OnLoad` uses `inst.components.trader` while it is nil | Check for nil |
| Pond OceanTree | `guard_pond_oceantrawler` | `OnLoad` assumes components that a burnt trawler no longer has | Check for nil |

## License

[MIT](LICENSE). Anyone may use, change and distribute this code, including inside other mods, as long as the copyright and license notice stays with it.

The three Brightmace reticule functions follow The Lunar Corruption's own code, and the license does not cover them.

The Workshop item also contains icons and a preview image, which are left out of this repository.

Fan project, not affiliated with Klei or with the authors of the supported mods.
