local chinese = locale == "zh" or locale == "zht" or locale == "zhr"
local function en_zh(en, zh)
    return chinese and zh or en
end

name = en_zh("Mod Stability Fixes", "模组稳定性修复 (Mod Stability Fixes)")
description = en_zh(
    "Optional fixes for the crashes and the lost progress of The Lunar Corruption 1.32, broom flight, EPIC inventory sorting, Silvan's axe reaction, Smooth Global Positions target indicators with EPIC, client/server netvar sync for Brightmace, Neon Hacker Gauntlet and Gingerbread Warg, Pond OceanTree burnt ocean_trawler reload, modded armor, dodge and resistance effects that current game builds skip on ordinary attacks, crashes from crafting at a station, from throwing heavy items, from the sea freezing over Island Adventures' Bioluminescence, from Content Expansion's Ripple Scarf in the ornament box and from its beaten Antlion leaving with Beneath the World Below, things in the sea that The Winterlands' ice destroys, the Feathery Canvas and Divining Rod that EPIC removes while other mods still use them, and invisible effects that The Lunar Corruption's clouds and plants leave behind on each player's computer, things that Content Expansion deletes from existing worlds, around Wagstaff's laboratories and where it adds an island, and server lag from Content Expansion's rooms and laboratory locators, from rainbow jellyfish and from long mod lists. Each fix runs only with its matching mod loaded, except the one for long mod lists. If one cannot find what it protects, the server says so in the chat when an admin is online.",
    "为月蚀 1.32 的崩溃与进度丢失、扫帚飞行、EPIC 物品栏整理、希尔凡的斧头反应、Smooth Global Positions 与 EPIC 的目标指示器冲突、月蚀重锤/霓虹黑客手套/姜饼座狼的客户端与服务器网络变量同步、池中木烧毁海洋拖网捕鱼器读档，新版游戏普通攻击跳过模组护甲、闪避与减伤效果，在制作站制作物品、投掷重物、岛屿冒险的荧光生物所在海面结冰、主线拓展的涟漪围巾放入饰品盒以及被击败的蚁狮离场（与“深埋之下”共用）时的崩溃，永冬之地的冰面摧毁海中物体的问题，EPIC 移除其他模组仍需使用的羽毛帆布和探测杖的问题，以及月蚀模组的腐化云和植物在每位玩家电脑上不断堆积的不可见特效，主线拓展重建瓦格斯塔夫实验室或添加岛屿时误删现有世界中的物品，以及主线拓展特殊房间、实验室定位仪、彩虹水母和大量模组造成的卡顿提供独立修复。除针对大量模组的修复外，仅在对应模组已加载时生效；若某项修复找不到其保护目标，管理员在线时服务器会在聊天中提示。"
)
author = "IsaacNepo"
version = "1.5.3"
-- Since 1.5.2 every Gingerbread Warg has two more network variables with Content Expansion 1.0.1.21, so an older version cannot
-- share a server with it. Raise this when a network variable changes again.
-- The game compares versions as text, so "1.0.10" would count as older than "1.0.7".
version_compatible = "1.5.2"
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

-- A title between the options: the game draws one when the only choice has no text. It has no name, so nothing is ever read from it.
local function header(label, labelZh)
    return {name = "", label = en_zh(label, labelZh), options = {{description = "", data = false}}, default = false}
end

configuration_options = {
    header("Content Expansion", "主线拓展"),
    option("guard_ce_rooms", "Content Expansion's rooms and server lag", "主线拓展特殊房间与服务器卡顿", "Stop Content Expansion from searching for its special rooms at every point of the map. With Island Adventures' monsoon puddles, that made the server lag.",
        "阻止主线拓展在地图上的每个位置都搜索其特殊房间。与岛屿冒险的季风水洼同时存在时，这种搜索会导致服务器卡顿。"),
    option("guard_ce_locator", "Content Expansion's laboratory locator", "主线拓展的实验室定位仪", "While someone holds a laboratory locator, Content Expansion searches the whole world for the laboratory many times a second, and the server lags. Find it directly.",
        "手持实验室定位仪时，主线拓展每秒会多次搜索整个世界来寻找实验室，导致服务器卡顿。改为直接查找。"),
    option("guard_ce_labs", "Content Expansion's laboratories", "主线拓展的实验室", "When Content Expansion moves or rebuilds Wagstaff's laboratories, clear only what is part of them. Your things near them stay, and so do the Shipwrecked junkyard, Wagstaff's arena at sea and natural lava ponds and hot springs.",
        "主线拓展迁移或重建瓦格斯塔夫实验室时，只清除实验室本身的部件。附近属于玩家的物品、海难的垃圾场、海上的瓦格斯塔夫竞技场以及天然的岩浆池和温泉都会保留。"),
    option("guard_ce_retrofit", "Content Expansion's islands in old worlds", "主线拓展向旧世界添加的岛屿", "When Content Expansion adds an island to a world that already exists, it deletes everything in that part of the sea. Use only a place without anything that could be yours. If there is none, no island is added.",
        "主线拓展向已有世界添加岛屿时，会删除该片海域中的所有物体。现在只会选择没有玩家物品的海域；如果没有合适的位置，则不添加岛屿。"),
    option("guard_ce_ripplescarf", "Ripple Scarf in the ornament box", "饰品盒中的涟漪围巾", "Prevent a server crash when Content Expansion's Ripple Scarf goes in or out of the ornament box, or when its owner changes equipment with the scarf inside. The scarf still protects from miasma and acid rain. Take it out of the box before turning this off.",
        "主线拓展的涟漪围巾放入或取出饰品盒，或玩家在围巾位于盒内时更换装备，防止服务器崩溃。围巾仍可免疫瘴气与酸雨。停用此项前，请先将围巾从盒中取出。"),
    option("guard_antlion_leaves", "Beaten Antlion leaving", "被击败的蚁狮离场", "Prevent a server crash when the Antlion that Content Expansion turns into a trader leaves, with the rain or after a hot or cold Thermal Stone, and Beneath the World Below's treasure bags are on.",
        "主线拓展将被击败的蚁狮变为商人。启用“深埋之下”的宝藏袋时，防止蚁狮因下雨或收到过热、过冷的暖石而离场时服务器崩溃。"),
    option("guard_ce_area_planar", "Content Expansion area planar damage", "主线拓展范围位面伤害", "Keep planar damage on area attacks when Content Expansion stops bosses from hitting each other.",
        "主线拓展禁止首领互相攻击时，保留范围攻击的位面伤害。"),
    option("guard_gauntlet_netvar", "Gauntlet netvar sync", "霓虹黑客手套网络同步", "Add whirlwind on clients for Content Expansion's Neon Hacker Gauntlet to prevent netvar desync.",
        "在客户端为主线拓展的霓虹黑客手套补充 whirlwind 组件，避免网络变量错位。"),
    option("guard_gingerbreadwarg_netvar", "Gingerbread Warg netvar sync", "姜饼座狼网络同步", "Create Content Expansion's phase 3 lighting net_events immediately on client and server, for every Gingerbread Warg.",
        "在客户端与服务器端立即创建主线拓展的三阶段光照网络事件，防止中途加入时网络变量错位。"),
    header("The Winterlands", "永冬之地"),
    option("guard_winterlands_ice", "Sea things and The Winterlands' ice", "永冬之地冰面与海中物体", "The ice of The Winterlands' Chillest Amulet no longer destroys what is in the sea, from any mod. The natural ice spares buildings, boats and whatever holds items.",
        "永冬之地的深寒护符产生的冰面不再摧毁海中的任何物体，无论来自哪个模组。自然形成的冰面会保留建筑、船只和装有物品的物体。"),
    header("Island Adventures", "岛屿冒险"),
    option("guard_ia_bioluminescence", "Bioluminescence on frozen sea", "结冰海面的荧光生物", "Prevent a server crash when the sea freezes over a Bioluminescence colony from Island Adventures - Shipwrecked, for example around a player with The Winterlands' Chillest Amulet. The lights that are not on the ice stay in the sea.",
        "岛屿冒险 - 海难的荧光生物群所在海面结冰时防止服务器崩溃，例如玩家佩戴永冬之地的深寒护符经过时。未被冰面覆盖的荧光生物会留在海中。"),
    option("guard_jellyfish_lights", "Rainbow jellyfish lights", "彩虹水母的灯光", "The rainbow jellyfish of Island Adventures change colour all the time, even far from every player. Pause them until someone comes near.",
        "岛屿冒险的彩虹水母即使远离所有玩家也会不停变色。暂停变色，直到有玩家靠近。"),
    header("The Lunar Corruption", "月蚀"),
    option("guard_corruption_cloud", "Lunar Corruption leftovers", "月蚀模组残留特效", "Clear the invisible effects that The Lunar Corruption's clouds, Moon Grass and Moon Reeds leave behind on each player's computer. They used to pile up until the world was loaded again. The marks on the ground behind a player taken over by the corruption also fade now, as on the server.",
        "清除月蚀模组的腐化云、Moon Grass 和 Moon Reeds 在每位玩家电脑上留下的不可见特效。这些特效原本会不断堆积，直到重新加载世界。被腐化占据的玩家在地面留下的痕迹现在也会像服务器端那样逐渐消失。"),
    option("guard_corruption_crashes", "The Lunar Corruption crashes", "月蚀崩溃修复", "Prevent crashes of The Lunar Corruption 1.32.5: when a player leaves with a white gem's light out, when a player in rainbow gem superform walks near a tree or boulder, when a corrupted beefalo is revived with the Gloom Bell, and when a player under the Nightberry's night vision is near a mass.",
        "防止月蚀 1.32.5 的崩溃：玩家带着白宝石光球离开时、玩家在彩虹宝石超级形态下靠近树木或岩石时、用阴郁皮弗娄牛铃复活腐化皮弗娄牛时，以及玩家在夜莓的夜视效果下靠近腐化核心时。"),
    option("guard_corruption_save", "Progress of the corruption", "腐化进度", "The Lunar Corruption 1.32 forgot the corruption of older worlds: a defeated one came back, and its phase started over. Keep it when the world opens. Also lets the Enlightened Infuser come at every full moon, not only once.",
        "月蚀 1.32 会丢失旧世界的腐化进度：已被击败的腐化会重新出现，阶段也会从头开始。打开世界时保留原有进度，并让 Enlightened Infuser 在每次满月时都能出现，而不只是一次。"),
    option("guard_brightmace_netvar", "Brightmace netvar sync", "月蚀重锤网络同步", "Add aoetargeting on clients for Lunar Corruption's Brightmace to prevent netvar desync.",
        "在客户端为月蚀重锤补充 aoetargeting 组件，避免网络变量错位并恢复范围准星。"),
    header("EPIC", "EPIC"),
    option("guard_autosort", "EPIC inventory sorting", "EPIC 物品栏整理", "Sort weapons with dynamic damage after weapons with fixed damage.",
        "将动态伤害武器排在固定伤害武器之后。"),
    option("guard_broom", "Broom flight", "扫帚飞行", "Suspend uneven-ground slowing during flight with EPIC.",
        "使用 EPIC 时，飞行期间暂停不平地形的减速效果。"),
    option("guard_sgp_epic", "SGP + EPIC indicators", "全局定位与 EPIC 指示器", "Guard Smooth Global Positions against target indicators removed by EPIC.",
        "在 EPIC 移除目标指示器时保护 Smooth Global Positions，防止空控件崩溃。"),
    option("restore_malbatross_weave", "Feathery Canvas with EPIC", "羽毛帆布（EPIC）", "Bring back the Feathery Canvas and its recipe when Heap of Foods, Content Expansion, The Winterlands or Uncompromising Mode runs with EPIC.",
        "更多料理、主线拓展、永冬之地或永不妥协与 EPIC 共用时，恢复羽毛帆布及其配方。"),
    option("restore_diviningrod", "Divining Rod with EPIC", "探测杖（EPIC）", "Bring back the Divining Rod when another mod has a recipe for it and EPIC removes it.",
        "其他模组提供探测杖配方而 EPIC 将其移除时，恢复探测杖。"),
    header("Pond OceanTree", "池中木"),
    option("guard_pond_oceantrawler", "Pond OceanTree trawler", "池中木海洋拖网捕鱼器", "Guard Pond OceanTree's ocean_trawler OnLoad callback when a burnt trawler reloads without container or oceantrawler components.",
        "保护池中木模组的海洋拖网捕鱼器读档回调，避免烧毁后的海洋拖网捕鱼器因缺少容器或捕鱼器组件崩溃。"),
    option("guard_pond_throw", "Heavy throws with Pond OceanTree", "重物投掷与池中木", "Prevent a server crash when a heavy item that cannot sink is thrown with Heavy, But Throwable and Pond OceanTree.",
        "Heavy, But Throwable 与池中木共用时，防止投掷无法沉水的重物导致服务器崩溃。"),
    header("Other mods", "其他模组"),
    option("guard_um_amulet", "Uncompromising Mode Construction Amulet", "永不妥协建造护符", "Stop Uncompromising Mode from spending the Construction Amulet on recipes it did not discount.",
        "避免永不妥协在未享受折扣的配方上消耗建造护符耐久。"),
    option("guard_warly_debuff", "Warly Rework effects", "沃利重做效果参数", "Keep the extra data some effects use, such as Abigail's, with Warly Rework.",
        "使用沃利重做时，保留部分效果（如阿比盖尔）所需的附加参数。"),
    option("guard_silvan", "Silvan's axe reaction", "希尔凡的斧头反应", "Run the axe reaction on the server.",
        "在服务器端触发斧头反应。"),
    header("Several mods at once", "涉及多个模组"),
    option("guard_attack_hooks", "Modded defenses on attacks", "模组防御效果", "Run damage rules from mods on ordinary attacks: armor, dodges and resistances, for players and enemies, plus extra damage those mods intended. A mount hit in its rider's place follows its own rules: a nearby Cherry Forest protector shields it.",
        "让模组的伤害规则在普通攻击中生效：玩家与敌人的护甲、闪避和减伤，以及这些模组设计的额外受伤。坐骑代替骑手受击时按坐骑自身的规则计算，附近的 Cherry Forest 保护装置（cherry_protector）会保护坐骑。"),
    option("guard_research_no_recipe", "Crafting station crash", "制作站崩溃", "Prevent a server crash when Content Expansion, Island Adventures or Desolation Forest unlocks a recipe at a crafting station, or at The Winterlands' Ursa Major, without saying which one.",
        "主线拓展、岛屿冒险或 Desolation Forest 在制作站或永冬之地的 Ursa Major 处解锁配方却未提供配方信息时，防止服务器崩溃。"),
    option("guard_mod_lookup", "Less work with many mods", "减少大量模组的开销", "The game searches its list of mods again and again whenever something appears. Remember where each mod is, so that many mods cost less.",
        "每当有物体出现时，游戏都会反复搜索模组列表。记住每个模组的位置，以减少大量模组带来的开销。"),
}
