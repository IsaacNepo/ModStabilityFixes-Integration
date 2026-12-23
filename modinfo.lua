local chinese = locale == "zh" or locale == "zht" or locale == "zhr"
local function en_zh(en, zh)
    return chinese and zh or en
end

name = en_zh("Mod Stability Fixes", "模组稳定性修复 (Mod Stability Fixes)")
description = en_zh(
    "Optional fixes for the King's Cane, broom flight, EPIC inventory sorting, Silvan's axe reaction, Smooth Global Positions target indicators with EPIC, client/server netvar sync for Brightmace, Neon Hacker Gauntlet and Gingerbread Warg, Pond OceanTree burnt ocean_trawler reload, Heap of Foods (up to 8.1-B) living Frostjaw OnLoad, modded armor, dodge and resistance effects that current game builds skip on ordinary attacks, crashes from crafting at a station and from throwing heavy items, and the Feathery Canvas and Divining Rod that EPIC removes while other mods still use them. Each fix runs only with its matching mod loaded. If one cannot find what it protects, the server says so in the chat when an admin is online.",
    "为国王手杖、扫帚飞行、EPIC 物品栏整理、希尔凡的斧头反应、Smooth Global Positions 与 EPIC 的目标指示器冲突、月蚀重锤/霓虹黑客手套/姜饼座狼的客户端与服务器网络变量同步、池中木烧毁海洋拖网捕鱼器读档、更多料理（8.1-B 及更早版本）未击败大霜鲨读档，新版游戏普通攻击跳过模组护甲、闪避与减伤效果，在制作站制作物品和投掷重物时的崩溃，以及 EPIC 移除其他模组仍需使用的羽毛帆布和探测杖的问题提供独立修复。仅在对应模组已加载时生效；若某项修复找不到其保护目标，管理员在线时服务器会在聊天中提示。"
)
author = "IsaacNepo"
version = "1.1"
-- 1.0.7 and 1.1 can share a server: no network variable differs between them. Raise this when one does.
-- The game compares versions as text, so "1.0.10" would count as older than "1.0.7".
version_compatible = "1.0.7"
api_version = 10
icon_atlas = "modicon.xml"
icon = "modicon.tex"
dst_compatible = true
client_only_mod = false
all_clients_require_mod = true
priority = -6666700000

local function option(key, label, labelZh, tip, tipZh)
    return {
        name = key,
        label = en_zh(label, labelZh),
        label_en = label, -- the chat warning uses both languages
        label_zh = labelZh,
        hover = en_zh(tip, tipZh),
        options = {
            {description = en_zh("Enabled", "启用"), data = true},
            {description = en_zh("Disabled", "停用"), data = false},
        },
        default = true,
    }
end

configuration_options = {
    option("guard_king_cane", "King's Cane", "国王手杖", "Use the base-game cane corruption behavior alongside Lunar Corruption.",
        "与月蚀模组共用时，保留国王手杖的原版腐化机制。"),
    option("guard_broom", "Broom flight", "扫帚飞行", "Suspend uneven-ground slowing during flight with EPIC.",
        "使用 EPIC 时，飞行期间暂停不平地形的减速效果。"),
    option("guard_autosort", "EPIC inventory sorting", "EPIC 物品栏整理", "Sort weapons with dynamic damage after weapons with fixed damage.",
        "将动态伤害武器排在固定伤害武器之后。"),
    option("guard_silvan", "Silvan's axe reaction", "希尔凡的斧头反应", "Run the axe reaction on the server.",
        "在服务器端触发斧头反应。"),
    option("guard_sgp_epic", "SGP + EPIC indicators", "全局定位与 EPIC 指示器", "Guard Smooth Global Positions against target indicators removed by EPIC.",
        "在 EPIC 移除目标指示器时保护 Smooth Global Positions，防止空控件崩溃。"),
    option("guard_brightmace_netvar", "Brightmace netvar sync", "月蚀重锤网络同步", "Add aoetargeting on clients for Lunar Corruption's Brightmace to prevent netvar desync.",
        "在客户端为月蚀重锤补充 aoetargeting 组件，避免网络变量错位并恢复范围准星。"),
    option("guard_gauntlet_netvar", "Gauntlet netvar sync", "霓虹黑客手套网络同步", "Add whirlwind on clients for Content Expansion's Neon Hacker Gauntlet to prevent netvar desync.",
        "在客户端为主线拓展的霓虹黑客手套补充 whirlwind 组件，避免网络变量错位。"),
    option("guard_gingerbreadwarg_netvar", "Gingerbread Warg netvar sync", "姜饼座狼网络同步", "Create Content Expansion's phase 3 lighting net_events immediately on client and server.",
        "在客户端与服务器端立即创建主线拓展的三阶段光照网络事件，防止中途加入时网络变量错位。"),
    option("guard_pond_oceantrawler", "Pond OceanTree trawler", "池中木海洋拖网捕鱼器", "Guard Pond OceanTree's ocean_trawler OnLoad callback when a burnt trawler reloads without container or oceantrawler components.",
        "保护池中木模组的海洋拖网捕鱼器读档回调，避免烧毁后的海洋拖网捕鱼器因缺少容器或捕鱼器组件崩溃。"),
    option("guard_hof_sharkboi", "Heap of Foods Frostjaw", "更多料理大霜鲨读档", "Guard Heap of Foods' sharkboi OnLoad when an undefeated Frostjaw reloads without a trader component. Heap of Foods 8.2-B already corrects it.",
        "保护更多料理模组的大霜鲨读档逻辑，避免未击败的大霜鲨因缺少交易组件崩溃。更多料理 8.2-B 已自行修复。"),
    option("guard_attack_hooks", "Modded defenses on attacks", "模组防御效果", "Run damage rules from mods on ordinary attacks: armor, dodges and resistances, for players and enemies, plus extra damage those mods intended. A mount hit in its rider's place follows its own rules: a nearby Cherry Forest protector shields it.",
        "让模组的伤害规则在普通攻击中生效：玩家与敌人的护甲、闪避和减伤，以及这些模组设计的额外受伤。坐骑代替骑手受击时按坐骑自身的规则计算，附近的 Cherry Forest 保护装置（cherry_protector）会保护坐骑。"),
    option("guard_ce_area_planar", "Content Expansion area planar damage", "主线拓展范围位面伤害", "Keep planar damage on area attacks when Content Expansion stops bosses from hitting each other.",
        "主线拓展禁止首领互相攻击时，保留范围攻击的位面伤害。"),
    option("guard_warly_debuff", "Warly Rework effects", "沃利重做效果参数", "Keep the extra data some effects use, such as Abigail's, with Warly Rework.",
        "使用沃利重做时，保留部分效果（如阿比盖尔）所需的附加参数。"),
    option("guard_um_amulet", "Uncompromising Mode Construction Amulet", "永不妥协建造护符", "Stop Uncompromising Mode from spending the Construction Amulet on recipes it did not discount.",
        "避免永不妥协在未享受折扣的配方上消耗建造护符耐久。"),
    option("restore_malbatross_weave", "Feathery Canvas with EPIC", "羽毛帆布（EPIC）", "Bring back the Feathery Canvas and its recipe when Heap of Foods, Content Expansion, The Winterlands or Uncompromising Mode runs with EPIC.",
        "更多料理、主线拓展、永冬之地或永不妥协与 EPIC 共用时，恢复羽毛帆布及其配方。"),
    option("restore_diviningrod", "Divining Rod with EPIC", "探测杖（EPIC）", "Bring back the Divining Rod when another mod has a recipe for it and EPIC removes it.",
        "其他模组提供探测杖配方而 EPIC 将其移除时，恢复探测杖。"),
    option("guard_research_no_recipe", "Crafting station crash", "制作站崩溃", "Prevent a server crash when Content Expansion, Island Adventures or Desolation Forest unlocks a recipe at a crafting station, or at The Winterlands' Ursa Major, without saying which one.",
        "主线拓展、岛屿冒险或 Desolation Forest 在制作站或永冬之地的 Ursa Major 处解锁配方却未提供配方信息时，防止服务器崩溃。"),
    option("guard_pond_throw", "Heavy throws with Pond OceanTree", "重物投掷与池中木", "Prevent a server crash when a heavy item that cannot sink is thrown with Heavy, But Throwable and Pond OceanTree.",
        "Heavy, But Throwable 与池中木共用时，防止投掷无法沉水的重物导致服务器崩溃。"),
}
