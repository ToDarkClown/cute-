"""Build and verify the Six-Zone B2 Scene Cluster Design Library (48 distinct recipes, 8 per region).

Reads ONLY tools/m45_scene_catalog.json (read-only) and verifies every single asset alias,
real display_size, real footprint, PNG file existence, and non-overlapping intra-cluster layout.
Outputs design/garden-guard/m45-gemini/six_zone_scene_clusters.json.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
CATALOG = json.loads((ROOT / "tools/m45_scene_catalog.json").read_text("utf-8-sig"))
OUT_JSON = Path(__file__).resolve().parent / "six_zone_scene_clusters.json"

REGION_NAMES = {
    "spring": "春芽萝卜田",
    "summer": "盛夏溪谷",
    "autumn": "金秋丰收镇",
    "forest": "萤火幽林",
    "snow": "冬雪山谷",
    "ancient": "远古萝卜之森",
}

REGION_META = {
    "spring": {
        "mood": "柔和春光、玻璃温室、粉白梨花与规整育苗畦",
        "anti_clutter": "留足草坪呼吸带；蝴蝶与落瓣点缀避开仓顶与弹道主线。",
    },
    "summer": {
        "mood": "垂柳浓荫、溪石浅滩、蒲草芦苇与克制点缀的蓝瓦水棚",
        "anti_clutter": "同图蓝瓦主建筑（hero_blue_roof_shed / sprite_010 / sprite_028）至多 1 处，保持溪岸道路清爽分明。",
    },
    "autumn": {
        "mood": "丰收麦垄、晒谷场、果酒谷仓、红果苹果树与满载南瓜车",
        "anti_clutter": "大麦田保留真实 3×2 体量；装饰苹果筐靠近建筑/树下成组，避免孤立摆在路旁被误认成可打宝箱。",
    },
    "forest": {
        "mood": "林隙橡果工坊、叶瓦菌菇屋、荧光菌丛、朽木与温暖火把",
        "anti_clutter": "保留树冠间的林隙留白供萤火与火把照明，火把光圈不淹没远程敌人预警。",
    },
    "snow": {
        "mood": "温泉馆、雪松暖汤池、高低错落的金星圣诞树簇、雪松与红松鼠活动区",
        "anti_clutter": "金星树与雪松按大中矮阶梯错落成簇，不排成整齐栅栏；给松鼠跳跃留出安全落点。",
    },
    "ancient": {
        "mood": "盘错古根、青芽遗门、青玉藏殿、残墙断垣、苔灯与低雾空地",
        "anti_clutter": "石门与遗迹拱洞保持背景纵深感，不贴路端冒充出怪口；苔草与薄雾烘托遗迹层次。",
    },
}

# Decor fallback sizing (matching B2 compositor real display scale)
DECOR_DISPLAY = {
    "s5_scene_bush_flower": ([30, 30], [1, 1]),
    "s5_scene_flower_patch": ([24, 24], [1, 1]),
    "s5_scene_grass_tuft": ([22, 22], [1, 1]),
    "s5_scene_fern": ([26, 26], [1, 1]),
    "s5_scene_prop_stones": ([26, 26], [1, 1]),
    "s5_scene_prop_haystack": ([34, 34], [1, 1]),
    "s5_scene_prop_branch": ([26, 26], [1, 1]),
    "s5_scene_bush_dark": ([26, 26], [1, 1]),
}

# Helper to define member tuples: (alias, role, [dx_cell, dy_cell], [px_nudge_x, px_nudge_y], is_low)
RECIPES_RAW = {
    "spring": [
        {
            "id": "SP-01", "name": "育苗玻璃温室庭", "scale_tier": "主地标",
            "intent": "以 4×3 玻璃育苗温室为核心，前接木框育苗畦、白篱与水桶，构成春芽田园最具代表性的农耕地标。",
            "compatible_regions": ["spring"],
            "members": [
                ("s74_spring_hero_propagation_house", "primary", [0, 0], [0, 0], False),
                ("s74_spring_hero_nursery_bed", "secondary", [4, 1], [-4, 2], False),
                ("s74_spring_hero_pale_boundary", "ground_low", [1, 3], [0, -8], True),
                ("s74_spring_hero_garden_flower", "ground_low", [3, 3], [4, -4], True),
                ("s5_scene_prop_bucket", "accent", [4, 0], [-6, 12], True),
            ],
            "dynamic_hooks": [
                {"type": "spring_petal_drift", "asset": "res://assets/garden_guard_s7_4/atmosphere/spring_petal_cup.png", "offset_cells": [2, 1], "note": "温室檐前轻量落瓣"},
                {"type": "butterfly_perch", "asset": "procedural_butterfly", "offset_cells": [3, 3], "note": "花丛低频栖息，避开路心"},
            ],
            "occlusion": {"level": "medium", "note": "温室顶部略超出北缘约 6px，北侧紧邻格优先留白或放道路，避免遮盖单格小箱血条。"},
            "placement_rules": "需 7×4 完整开阔空地；每图最多 1 组大型建筑，与边缘至少留 1 格呼吸带。",
        },
        {
            "id": "SP-02", "name": "梨花赏春庭院", "scale_tier": "次景群",
            "intent": "双株粉瓣梨花树（3×2 + 2×2）围出春日树荫，树桩与矮灌木形成小院歇脚角。",
            "compatible_regions": ["spring"],
            "members": [
                ("s74_spring_sprite_031", "primary", [0, 0], [0, 0], False),
                ("s74_spring_hero_pear_blossom", "secondary", [3, 0], [-4, 6], False),
                ("s5_scene_prop_stump", "accent", [1, 2], [4, -4], False),
                ("s5_scene_bush_round", "accent", [2, 2], [-2, -2], False),
                ("s74_spring_hero_garden_flower", "ground_low", [3, 2], [0, -4], True),
            ],
            "dynamic_hooks": [
                {"type": "spring_petal_drift", "asset": "res://assets/garden_guard_s7_4/atmosphere/spring_petal_cup.png", "offset_cells": [2, 1], "note": "粉梨冠下飘瓣源点"},
            ],
            "occlusion": {"level": "medium", "note": "梨花树冠高 114px，树冠后排避免贴放高价值免费强位。"},
            "placement_rules": "适合中后段弯道外侧，形成柔美花荫背景而不抢主道读图。",
        },
        {
            "id": "SP-03", "name": "绿梨丰产果园", "scale_tier": "次景群",
            "intent": "青绿春梨树与幼梨错落成组，树下配木桶与收果木箱，突出春季生机而非单一粉色。",
            "compatible_regions": ["spring", "summer"],
            "members": [
                ("s74_spring_hero_spring_pear", "primary", [0, 0], [0, 0], False),
                ("s74_spring_sprite_004", "secondary", [2, 0], [-4, 8], False),
                ("s5_scene_prop_barrel", "ground_low", [0, 2], [8, -8], True),
                ("s5_scene_prop_crate", "ground_low", [1, 2], [-4, -6], True),
                ("s74_spring_hero_garden_flower", "ground_low", [2, 2], [0, -4], True),
            ],
            "dynamic_hooks": [
                {"type": "butterfly_perch", "asset": "procedural_butterfly", "offset_cells": [2, 2], "note": "果园花缘间歇起落"},
            ],
            "occlusion": {"level": "low", "note": "两株绿梨体量适中（97/76px），遮挡轻微。"},
            "placement_rules": "4×3 紧凑果园，适合与温室错开摆放在地图对角形成色调呼应。",
        },
        {
            "id": "SP-04", "name": "花荫大苗圃坊", "scale_tier": "主地标",
            "intent": "完整保留 5×3 大体量花荫苗圃主体，前缘仅配轻巧花丛与工具桶，不额外堆砌实体。",
            "compatible_regions": ["spring"],
            "members": [
                ("s74_spring_sprite_005", "primary", [0, 0], [0, 0], False),
                ("s5_scene_prop_bucket", "ground_low", [1, 3], [6, -10], True),
                ("s5_scene_prop_crate", "ground_low", [2, 3], [-4, -10], True),
                ("s74_spring_hero_garden_flower", "ground_low", [4, 3], [-6, -8], True),
            ],
            "dynamic_hooks": [
                {"type": "spring_petal_drift", "asset": "res://assets/garden_guard_s7_4/atmosphere/spring_petal_cup.png", "offset_cells": [4, 1], "note": "右侧粉树落瓣点"},
            ],
            "occlusion": {"level": "high", "note": "5×3 超大主体（282×143px），仅限舒展大图空白区使用，禁止贴近唯一前排强守位。"},
            "placement_rules": "单独承担全图视觉重心，放后同图不再叠加温室以免超载。",
        },
        {
            "id": "SP-05", "name": "白篱萝卜菜畦", "scale_tier": "主地标",
            "intent": "白篱围栏萝卜坡（3×2）配长条萝卜畦（3×1），展现《守住萝卜田》核心农作主题。",
            "compatible_regions": ["spring"],
            "members": [
                ("s74_spring_sprite_018", "primary", [0, 0], [0, 0], False),
                ("s74_spring_sprite_007", "secondary", [0, 2], [0, -4], False),
                ("s74_spring_hero_pale_boundary", "ground_low", [3, 0], [-6, 10], True),
                ("s5_scene_prop_crate", "ground_low", [3, 1], [-8, 0], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "低矮农田菜畦，无高耸遮挡，视野极佳。"},
            "placement_rules": "适合中场靠近路弯处摆放，贴地低矮不挡弹道与血条。",
        },
        {
            "id": "SP-06", "name": "绯樱花篱小径", "scale_tier": "边景林群",
            "intent": "高低错落的两株粉花树配水平白篱与双花丛，营造春田边界疏朗林带而非厚墙。",
            "compatible_regions": ["spring"],
            "members": [
                ("s74_spring_sprite_033", "primary", [0, 0], [0, 0], False),
                ("s74_spring_hero_pear_blossom", "secondary", [2, 0], [-6, 4], False),
                ("s74_spring_hero_pale_boundary", "ground_low", [0, 2], [8, -8], True),
                ("s74_spring_hero_garden_flower", "ground_low", [2, 2], [-4, -6], True),
                ("s74_spring_hero_garden_flower", "ground_low", [3, 2], [2, -6], True),
            ],
            "dynamic_hooks": [
                {"type": "spring_petal_drift", "asset": "res://assets/garden_guard_s7_4/atmosphere/spring_petal_cup.png", "offset_cells": [1, 1], "note": "边景轻风落瓣"},
            ],
            "occlusion": {"level": "low", "note": "白篱和花丛为 0 占格底饰，前缘格仍可正常布阵。"},
            "placement_rules": "用于地图南北边沿空隙，与其他边景间隔至少 3 格避免围墙化。",
        },
        {
            "id": "SP-07", "name": "育苗作业角", "scale_tier": "次景群",
            "intent": "标准 3×2 木框育苗畦搭配绿梨小树与水桶木桶，适合中等空地。",
            "compatible_regions": ["spring"],
            "members": [
                ("s74_spring_hero_nursery_bed", "primary", [0, 1], [0, 0], False),
                ("s74_spring_sprite_004", "secondary", [3, 0], [-6, 8], False),
                ("s5_scene_prop_barrel", "ground_low", [0, 0], [8, 10], True),
                ("s5_scene_prop_bucket", "ground_low", [1, 0], [-4, 12], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "主体矮平，仅右侧绿树微高，易于融入路网内弯。"},
            "placement_rules": "5×3 弹性小地标，可在缺少 4×3 温室位时担当主景。",
        },
        {
            "id": "SP-08", "name": "树桩花篱小憩岛", "scale_tier": "紧凑岛",
            "intent": "仅占 2 格实体的微型景岛（树桩 + 圆灌木 + 零占格花丛与白篱），专治紧凑多路弯心留白。",
            "compatible_regions": ["spring", "summer"],
            "members": [
                ("s5_scene_prop_stump", "primary", [0, 0], [4, 2], False),
                ("s5_scene_bush_round", "secondary", [1, 0], [-4, 4], False),
                ("s74_spring_hero_garden_flower", "ground_low", [0, 1], [6, -10], True),
                ("s74_spring_hero_pale_boundary", "ground_low", [1, 1], [-8, -10], True),
            ],
            "dynamic_hooks": [
                {"type": "butterfly_perch", "asset": "procedural_butterfly", "offset_cells": [0, 1], "note": "小憩花丛蝶影"},
            ],
            "occlusion": {"level": "low", "note": "超矮小物，零遮挡风险。"},
            "placement_rules": "用于多路图或趣味图内部窄岛，不挤占核心强守位。",
        },
    ],

    "summer": [
        {
            "id": "SU-01", "name": "溪畔垂柳清岸", "scale_tier": "次景群",
            "intent": "大溪柳与夏柳错落成荫，岸脚配光滑溪石、芦苇蒲草与碎花草丛，呈现盛夏清凉溪岸。",
            "compatible_regions": ["summer"],
            "members": [
                ("s74_summer_hero_riverside_willow", "primary", [0, 0], [0, 0], False),
                ("s74_summer_sprite_026", "secondary", [2, 0], [-6, 6], False),
                ("s74_summer_hero_smooth_stone", "accent", [1, 2], [2, -6], False),
                ("s74_summer_hero_reed_clump", "ground_low", [2, 2], [-4, -4], True),
                ("s74_summer_sprite_053", "ground_low", [0, 2], [6, -6], True),
            ],
            "dynamic_hooks": [
                {"type": "willow_sway", "asset": "res://assets/garden_guard_s7_4/summer/props/hero_riverside_willow.png", "offset_cells": [1, 1], "note": "微风柳丝轻晃参考点"},
            ],
            "occlusion": {"level": "medium", "note": "溪柳高 110px，树冠圆润，北侧邻格留作路边过渡。"},
            "placement_rules": "盛夏核心自然景群，适合沿水闸或河道折返外侧成片呼吸布置。",
        },
        {
            "id": "SU-02", "name": "蓝瓦避暑水棚", "scale_tier": "主地标",
            "intent": "蓝瓦小屋依托高大溪柳遮阴，屋前摆放水桶、木桶与小白花，体现水乡农舍生活感。",
            "compatible_regions": ["summer"],
            "members": [
                ("s74_summer_hero_riverside_willow", "secondary", [0, 0], [4, -4], False),
                ("s74_summer_hero_blue_roof_shed", "primary", [2, 0], [-4, 6], False),
                ("s5_scene_prop_bucket", "ground_low", [2, 2], [6, -10], True),
                ("s5_scene_prop_barrel", "ground_low", [3, 2], [-6, -10], True),
                ("s74_summer_sprite_016", "ground_low", [1, 2], [4, -8], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "medium", "note": "蓝瓦棚 94×90px；同图放置此组后不再重复放 sprite_010 或 sprite_028 蓝屋。"},
            "placement_rules": "4×3 主景地标，避免紧贴出怪口遮挡首段来敌。",
        },
        {
            "id": "SU-03", "name": "浅溪白花卵石滩", "scale_tier": "紧凑岛",
            "intent": "大圆卵石居中，四周环绕扁石、双卵石、蒲草与水边小白花，清爽低矮不挡视线。",
            "compatible_regions": ["summer"],
            "members": [
                ("s74_summer_hero_smooth_stone", "primary", [1, 0], [0, 2], False),
                ("s74_summer_sprite_054", "ground_low", [0, 0], [8, 6], True),
                ("s74_summer_sprite_019", "ground_low", [2, 0], [-6, 4], True),
                ("s74_summer_hero_reed_clump", "ground_low", [1, 1], [0, -8], True),
                ("s74_summer_sprite_018", "ground_low", [0, 1], [8, -6], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "仅占 1 格实体的卵石滩，其余全为可部署底饰，零遮挡风险。"},
            "placement_rules": "绝佳浅滩/水闸旁点景，既保生态语义又不吃关键守位。",
        },
        {
            "id": "SU-04", "name": "蒲草芦苇湿岸", "scale_tier": "紧凑岛",
            "intent": "茂密花灌木（2×2）伴圆灌木、蒲草与水石，勾勒夏日水渠与湿岸过渡带。",
            "compatible_regions": ["summer", "spring"],
            "members": [
                ("s74_summer_sprite_039", "primary", [0, 0], [0, 0], False),
                ("s5_scene_bush_round", "accent", [2, 1], [-6, -2], False),
                ("s74_summer_hero_reed_clump", "ground_low", [0, 2], [6, -10], True),
                ("s74_summer_sprite_053", "ground_low", [1, 2], [-2, -10], True),
                ("s74_summer_sprite_019", "ground_low", [2, 0], [-4, 10], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "植被主体不高（84px），贴水闸湿地外侧极协调。"},
            "placement_rules": "3×3 湿岸景群，适配 Q05 自动水闸湿地段外沿。",
        },
        {
            "id": "SU-05", "name": "树荫水渠工坊棚", "scale_tier": "主地标",
            "intent": "3×2 树旁蓝瓦棚连体主景，前接木栅栏、水桶与芦苇丛，还原田间水渠边的小型农事建筑。",
            "compatible_regions": ["summer"],
            "members": [
                ("s74_summer_sprite_010", "primary", [0, 0], [0, 0], False),
                ("s5_scene_prop_fence", "accent", [0, 2], [8, -8], False),
                ("s5_scene_prop_bucket", "ground_low", [1, 2], [0, -8], True),
                ("s74_summer_hero_reed_clump", "ground_low", [2, 2], [-4, -8], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "medium", "note": "建筑自带树冠，与 SU-02/SU-06 互斥，同图只择其一。"},
            "placement_rules": "需 3×3 开阔位，优先靠近外弯空地。",
        },
        {
            "id": "SU-06", "name": "蓝顶井亭备水院", "scale_tier": "次景群",
            "intent": "蓝顶小亭与绿荫夏树相依，庭前设水桶、木桶与扁溪石，构成紧凑备水小院。",
            "compatible_regions": ["summer"],
            "members": [
                ("s74_summer_sprite_028", "primary", [0, 0], [0, 0], False),
                ("s74_summer_sprite_006", "secondary", [2, 0], [-6, 4], False),
                ("s5_scene_prop_barrel", "ground_low", [0, 2], [8, -8], True),
                ("s5_scene_prop_bucket", "ground_low", [1, 2], [-2, -8], True),
                ("s74_summer_sprite_054", "ground_low", [2, 2], [-4, -6], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "亭高仅 71px，遮挡温和；与 SU-02/SU-05 互斥控蓝屋总量。"},
            "placement_rules": "4×3 紧凑庭院，适合中小型地图。",
        },
        {
            "id": "SU-07", "name": "双柳拂风夏荫坡", "scale_tier": "边景林群",
            "intent": "两款形态不同的夏柳（048/052）错位搭配矮灌与溪花，营造自然不呆板的夏林边景。",
            "compatible_regions": ["summer"],
            "members": [
                ("s74_summer_sprite_048", "primary", [0, 0], [0, 0], False),
                ("s74_summer_sprite_052", "secondary", [2, 0], [-6, 8], False),
                ("s74_summer_sprite_016", "ground_low", [1, 2], [2, -8], True),
                ("s74_summer_sprite_018", "ground_low", [2, 2], [-4, -6], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "仅占 4×2 实体，轻盈透气，避免边缘堆厚墙。"},
            "placement_rules": "适合做地图角落自然林群，与其他树群间隔留白。",
        },
        {
            "id": "SU-08", "name": "荫下木栅纳凉角", "scale_tier": "次景群",
            "intent": "夏树两株护住短木栅栏、圆灌木与光滑大卵石，形成有层次的乡间路口小景。",
            "compatible_regions": ["summer"],
            "members": [
                ("s74_summer_sprite_007", "primary", [0, 0], [0, 0], False),
                ("s74_summer_sprite_012", "secondary", [2, 0], [-4, 4], False),
                ("s5_scene_prop_fence", "accent", [0, 2], [6, -6], False),
                ("s5_scene_bush_round", "accent", [1, 2], [0, -6], False),
                ("s74_summer_hero_smooth_stone", "accent", [2, 2], [-4, -4], False),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "前排全为低矮木栅与石头，不遮后方守卫视野。"},
            "placement_rules": "4×3 结构，适合中段折返外侧作为视觉锚点。",
        },
    ],

    "autumn": [
        {
            "id": "AU-01", "name": "金穗麦田晒谷场", "scale_tier": "主地标",
            "intent": "完整保留 3×2 丰收麦田垄，场边紧挨扎麦捆、干草垛与木箱，一眼定调金秋丰收。",
            "compatible_regions": ["autumn"],
            "members": [
                ("s74_autumn_hero_harvest_furrows", "primary", [0, 0], [0, 0], False),
                ("s74_autumn_bound_wheat", "accent", [3, 0], [-6, 4], False),
                ("s74_autumn_hero_wheat_bale", "accent", [3, 1], [-6, -2], False),
                ("s5_scene_prop_crate", "ground_low", [1, 2], [4, -10], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "麦田扁平贴地（83px），零视线遮挡；避免与寻宝草堆孤立混摆。"},
            "placement_rules": "金秋首选主景（4×3），保持大块田垄的真实体量与舒展留白。",
        },
        {
            "id": "AU-02", "name": "铜顶丰收谷仓院", "scale_tier": "主地标",
            "intent": "铜顶谷仓倚靠金秋树荫，门前摆放果酒木桶与成筐新摘苹果，温暖丰足。",
            "compatible_regions": ["autumn"],
            "members": [
                ("s74_autumn_hero_copper_barn", "primary", [0, 0], [0, 0], False),
                ("s74_autumn_sprite_007", "secondary", [2, 0], [-6, -2], False),
                ("s5_scene_prop_barrel", "ground_low", [0, 2], [8, -10], True),
                ("s74_autumn_hero_apple_crate", "ground_low", [1, 2], [-4, -10], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "苹果筐紧贴谷仓门前底饰位，绝不独立放路边以免混淆寻宝箱。"},
            "placement_rules": "4×3 丰收农舍组，适合做远端视点地标。",
        },
        {
            "id": "AU-03", "name": "屋檐秋收果蔬摊", "scale_tier": "主地标",
            "intent": "铜檐市集摊铺前摆南瓜堆、苹果筐与木箱，展现丰收镇热热闹闹的集市角。",
            "compatible_regions": ["autumn"],
            "members": [
                ("s74_autumn_hero_copper_market", "primary", [0, 0], [0, 0], False),
                ("s74_autumn_pumpkin_patch", "accent", [2, 1], [-6, 2], False),
                ("s74_autumn_hero_apple_crate", "ground_low", [0, 2], [6, -10], True),
                ("s5_scene_prop_crate", "ground_low", [1, 2], [-4, -10], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "摊铺低矮（67px），极利于保持战场开阔感。"},
            "placement_rules": "3×3 紧凑地标，适合与 Q07 护送停靠站点遥相呼应。",
        },
        {
            "id": "AU-04", "name": "红果满枝苹果园", "scale_tier": "次景群",
            "intent": "硕果苹果树配橙金秋树成对组合，树脚置苹果筐与采果水桶，色彩层次丰沛。",
            "compatible_regions": ["autumn"],
            "members": [
                ("s74_autumn_hero_harvest_apple_tree", "primary", [0, 0], [0, 0], False),
                ("s74_autumn_sprite_008", "secondary", [2, 0], [-6, 6], False),
                ("s74_autumn_hero_apple_crate", "ground_low", [0, 2], [8, -8], True),
                ("s5_scene_prop_bucket", "ground_low", [1, 2], [-4, -8], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "树高 87/73px，冠幅圆整无尖锐突刺遮挡。"},
            "placement_rules": "4×3 果园景群，适合铺陈在长路弯外。",
        },
        {
            "id": "AU-05", "name": "满载南瓜丰收车", "scale_tier": "主地标",
            "intent": "3×2 满载南瓜大木车为核心，车侧堆放扎麦捆、南瓜地与装货木箱，动感十足。",
            "compatible_regions": ["autumn"],
            "members": [
                ("s74_autumn_harvest_wain", "primary", [0, 0], [0, 0], False),
                ("s74_autumn_pumpkin_patch", "accent", [3, 1], [-6, 0], False),
                ("s74_autumn_bound_wheat", "accent", [3, 0], [-6, 4], False),
                ("s5_scene_prop_crate", "ground_low", [1, 2], [0, -10], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "丰收车外形独特易与路径区分，不放进护送主路以免与护送车混淆。"},
            "placement_rules": "4×3 作业场景，在非护送关尤其亮眼；护送关优先放在外围远角。",
        },
        {
            "id": "AU-06", "name": "树荫鲜果榨汁坊", "scale_tier": "主地标",
            "intent": "高大木构榨汁亭（2×2）配金秋阔叶树，前设木桶、苹果筐与接汁桶，极富手工匠意。",
            "compatible_regions": ["autumn"],
            "members": [
                ("s74_autumn_cider_press", "primary", [0, 0], [0, 0], False),
                ("s74_autumn_sprite_034", "secondary", [2, 0], [-4, 6], False),
                ("s5_scene_prop_barrel", "ground_low", [0, 2], [8, -8], True),
                ("s74_autumn_hero_apple_crate", "ground_low", [1, 2], [0, -8], True),
                ("s5_scene_prop_bucket", "ground_low", [2, 2], [-6, -8], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "medium", "note": "榨汁亭高 104px，北侧邻格留作自然留白。"},
            "placement_rules": "4×3 特色作坊组，适合替代谷仓提供差异化视觉重心。",
        },
        {
            "id": "AU-07", "name": "金枫麦捆叠垛角", "scale_tier": "边景林群",
            "intent": "两株不同暖色秋树（012/037）前立成束金麦捆与草垛，构成疏朗暖金边林。",
            "compatible_regions": ["autumn"],
            "members": [
                ("s74_autumn_sprite_012", "primary", [0, 0], [0, 0], False),
                ("s74_autumn_sprite_037", "secondary", [2, 0], [-6, 6], False),
                ("s74_autumn_bound_wheat", "accent", [0, 2], [6, -6], False),
                ("s74_autumn_hero_wheat_bale", "accent", [1, 2], [-2, -6], False),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "树冠高度温和（69/62px），通透舒适。"},
            "placement_rules": "4×3 边景林带单元，保持与相邻组 ≥2 格草地留白。",
        },
        {
            "id": "AU-08", "name": "田畔南瓜果筐小站", "scale_tier": "紧凑岛",
            "intent": "仅占 2 格实体的南瓜与麦捆组合，点缀苹果筐与木桶，适配紧凑弯心。",
            "compatible_regions": ["autumn"],
            "members": [
                ("s74_autumn_pumpkin_patch", "primary", [0, 0], [2, 2], False),
                ("s74_autumn_hero_wheat_bale", "secondary", [1, 0], [-4, 4], False),
                ("s74_autumn_hero_apple_crate", "ground_low", [0, 1], [6, -8], True),
                ("s5_scene_prop_barrel", "ground_low", [1, 1], [-4, -8], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "超矮小物组合，绝不遮挡血条或弹道。"},
            "placement_rules": "2×2 紧凑岛，为多弯路网补足秋意而不吞守位。",
        },
    ],

    "forest": [
        {
            "id": "FO-01", "name": "橡果灯影工坊", "scale_tier": "主地标",
            "intent": "3×3 橡果圆顶工坊为主体，前挂橡果提灯，侧伴湿润菌菇与树桩，构建幽林核心故事地标。",
            "compatible_regions": ["forest"],
            "members": [
                ("s74_forest_hero_acorn_workshop", "primary", [0, 0], [0, 0], False),
                ("s74_forest_hero_acorn_lantern", "accent", [3, 1], [-6, 4], False),
                ("s5_scene_wet_mushroom", "accent", [3, 2], [-6, -2], False),
                ("s5_scene_prop_stump", "ground_low", [1, 3], [0, -10], True),
            ],
            "dynamic_hooks": [
                {"type": "torch_flame", "asset": "res://assets/garden_guard_s7_4/atmosphere/torch_atlas.png", "offset_cells": [3, 1], "note": "工坊门前暖光火把/灯晕挂点"},
                {"type": "firefly_swarm", "asset": "res://assets/garden_guard_s7_4/atmosphere/firefly_core.png", "offset_cells": [2, 3], "note": "工坊前微光萤火漂浮区"},
            ],
            "occlusion": {"level": "high", "note": "工坊高 141px，北侧邻格不可安排小箱或关键点击脚位。"},
            "placement_rules": "4×4 幽林主地标，每图至多 1 处，留足外围林隙亮度。",
        },
        {
            "id": "FO-02", "name": "阔叶菌菇林屋", "scale_tier": "主地标",
            "intent": "2×3 叶瓦林屋旁横卧青苔朽木（2×2），配荧光菌菇与橡果挂灯，静谧神秘。",
            "compatible_regions": ["forest"],
            "members": [
                ("s74_forest_hero_leaf_tile_hut", "primary", [0, 0], [0, 0], False),
                ("s5_scene_wet_log", "secondary", [2, 1], [-4, 2], False),
                ("s5_scene_wet_mushroom", "accent", [2, 0], [-2, 10], False),
                ("s74_forest_hero_acorn_lantern", "accent", [3, 0], [-8, 10], False),
            ],
            "dynamic_hooks": [
                {"type": "firefly_swarm", "asset": "res://assets/garden_guard_s7_4/atmosphere/firefly_core.png", "offset_cells": [2, 1], "note": "朽木菌床萤火聚集点"},
            ],
            "occlusion": {"level": "medium", "note": "叶瓦屋高 119px，屋顶尖端略高，北侧留 1 格缓冲。"},
            "placement_rules": "4×3 建筑组合，可作为 FO-01 之外的轻盈林屋备选。",
        },
        {
            "id": "FO-03", "name": "萤火林隙大聚落", "scale_tier": "主地标",
            "intent": "完整呈现 6×3 萤火林隙大景（横跨苔木桥与林木群），前缘仅以提灯与碎石点亮。",
            "compatible_regions": ["forest"],
            "members": [
                ("s74_forest_sprite_051", "primary", [0, 0], [0, 0], False),
                ("s74_forest_hero_acorn_lantern", "accent", [2, 3], [0, -8], False),
                ("s5_scene_prop_stump", "ground_low", [3, 3], [0, -8], True),
                ("s74_forest_sprite_023", "ground_low", [4, 3], [-4, -8], True),
            ],
            "dynamic_hooks": [
                {"type": "firefly_swarm", "asset": "res://assets/garden_guard_s7_4/atmosphere/firefly_core.png", "offset_cells": [3, 2], "note": "林隙主萤火群落"},
                {"type": "torch_flame", "asset": "res://assets/garden_guard_s7_4/atmosphere/torch_atlas.png", "offset_cells": [1, 3], "note": "林隙入口火把点"},
            ],
            "occlusion": {"level": "high", "note": "6×3 超宽主景（289×147px），仅限舒展大图外侧大片留白使用。"},
            "placement_rules": "独占地标配额，避免与其他大建筑同屏争抢空间。",
        },
        {
            "id": "FO-04", "name": "发光菌丛朽木床", "scale_tier": "紧凑岛",
            "intent": "青苔倒木配双簇荧光蘑菇、暗绿灌木与苔石，低矮通透又极具幽林辨识度。",
            "compatible_regions": ["forest", "ancient"],
            "members": [
                ("s5_scene_wet_log", "primary", [0, 0], [0, 0], False),
                ("s5_scene_wet_mushroom", "accent", [2, 0], [-6, 6], False),
                ("s5_scene_wet_mushroom", "accent", [2, 1], [-6, -4], False),
                ("s5_scene_bush_dark", "ground_low", [0, 2], [6, -10], True),
                ("s74_forest_sprite_014", "ground_low", [1, 2], [-4, -10], True),
            ],
            "dynamic_hooks": [
                {"type": "firefly_swarm", "asset": "res://assets/garden_guard_s7_4/atmosphere/firefly_core.png", "offset_cells": [2, 0], "note": "菌丛微光萤点"},
            ],
            "occlusion": {"level": "low", "note": "全组高度 ≤65px，绝不遮挡血条与路标。"},
            "placement_rules": "3×3 紧凑自然群，非常适合靠近主路弯心营造夜间氛围。",
        },
        {
            "id": "FO-05", "name": "深荫连冠火把林", "scale_tier": "边景林群",
            "intent": "阔冠幽林大树（3×2）配深绿高松（2×2），林缘立橡果挂灯与火把挂点，兼顾夜林纵深与照明。",
            "compatible_regions": ["forest"],
            "members": [
                ("s74_forest_hero_soft_forest_tree", "primary", [0, 0], [0, 0], False),
                ("s74_forest_sprite_059", "secondary", [3, 0], [-6, 2], False),
                ("s74_forest_hero_acorn_lantern", "accent", [1, 2], [4, -6], False),
                ("s5_scene_bush_dark", "ground_low", [2, 2], [-2, -8], True),
            ],
            "dynamic_hooks": [
                {"type": "torch_flame", "asset": "res://assets/garden_guard_s7_4/atmosphere/torch_atlas.png", "offset_cells": [1, 2], "note": "路边主火把位（羽化光晕，不掩远程预警）"},
            ],
            "occlusion": {"level": "medium", "note": "林冠宽厚，适合放在棋盘外围或大弯背面。"},
            "placement_rules": "5×3 林带单元，避免沿边缘无间隙排满。",
        },
        {
            "id": "FO-06", "name": "幽潭苔石芦苇角", "scale_tier": "次景群",
            "intent": "宽阔苔冠树（3×2）护住池边暗芦苇与成组圆苔石，带来幽林湿潭意象。",
            "compatible_regions": ["forest"],
            "members": [
                ("s74_forest_sprite_060", "primary", [0, 0], [0, 0], False),
                ("s74_forest_hero_pond_reeds", "ground_low", [0, 2], [8, -8], True),
                ("s74_forest_sprite_023", "ground_low", [1, 2], [0, -8], True),
                ("s74_forest_sprite_028", "ground_low", [2, 2], [-6, -8], True),
            ],
            "dynamic_hooks": [
                {"type": "firefly_swarm", "asset": "res://assets/garden_guard_s7_4/atmosphere/firefly_core.png", "offset_cells": [1, 2], "note": "苇岸萤火低飞"},
            ],
            "occlusion": {"level": "low", "note": "下排全为 0 占格底饰，前缘空地完整保留给玩家布阵。"},
            "placement_rules": "3×3 水岸树群，极省可部署空间。",
        },
        {
            "id": "FO-07", "name": "双冠夜灯守林隙", "scale_tier": "次景群",
            "intent": "2×2 双冠幽林树伴随橡果挂灯、荧光菇与苔石，精炼构图不冗杂。",
            "compatible_regions": ["forest"],
            "members": [
                ("s74_forest_sprite_062", "primary", [0, 0], [0, 0], False),
                ("s74_forest_hero_acorn_lantern", "accent", [2, 0], [-6, 8], False),
                ("s5_scene_wet_mushroom", "accent", [2, 1], [-6, -2], False),
                ("s74_forest_sprite_028", "ground_low", [0, 2], [8, -10], True),
            ],
            "dynamic_hooks": [
                {"type": "torch_flame", "asset": "res://assets/garden_guard_s7_4/atmosphere/torch_atlas.png", "offset_cells": [2, 0], "note": "小型火把补光点"},
            ],
            "occlusion": {"level": "low", "note": "树高仅 78px，视野清晰。"},
            "placement_rules": "3×3 轻盈林隙组，适合 Q08 首领战中段留明照明。",
        },
        {
            "id": "FO-08", "name": "树桩微光路引岛", "scale_tier": "紧凑岛",
            "intent": "仅占 2 格实体的挂灯与菌菇微岛，树桩与苔石作底饰，专为多路交错图补光点睛。",
            "compatible_regions": ["forest"],
            "members": [
                ("s74_forest_hero_acorn_lantern", "primary", [0, 0], [2, 0], False),
                ("s5_scene_wet_mushroom", "secondary", [1, 0], [-6, 4], False),
                ("s5_scene_prop_stump", "ground_low", [0, 1], [6, -10], True),
                ("s74_forest_sprite_014", "ground_low", [1, 1], [-4, -10], True),
            ],
            "dynamic_hooks": [
                {"type": "firefly_swarm", "asset": "res://assets/garden_guard_s7_4/atmosphere/firefly_core.png", "offset_cells": [0, 0], "note": "微光引路萤火"},
            ],
            "occlusion": {"level": "low", "note": "高度 ≤51px，零遮挡。"},
            "placement_rules": "2×2 超紧凑光岛，可安全放入多路合流夹角。",
        },
    ],

    "snow": [
        {
            "id": "SN-01", "name": "雪坡暖汤温泉馆", "scale_tier": "主地标",
            "intent": "4×3 冬雪温泉馆为核心，门前接石阶、暖灯与积雪岩，传递冬日温泉村的温暖对比。",
            "compatible_regions": ["snow"],
            "members": [
                ("s74_snow_hero_snow_spa_lodge", "primary", [0, 0], [0, 0], False),
                ("s74_snow_hero_bath_steps", "ground_low", [1, 3], [0, -10], True),
                ("s74_snow_hero_warm_porch_lamp", "accent", [3, 3], [-4, -8], False),
                ("s74_snow_hero_snow_rock", "secondary", [4, 1], [-6, 6], False),
            ],
            "dynamic_hooks": [
                {"type": "snow_squirrel_pad", "asset": "res://assets/garden_guard_s7_4/snow/props/s74_g250_red_squirrel.png", "offset_cells": [4, 2], "note": "松鼠屋檐/岩侧安全静候落点"},
            ],
            "occlusion": {"level": "high", "note": "温泉馆 186×141px，屋顶较高，北侧邻格留作道路或背景雪地。"},
            "placement_rules": "6×4 冬季核心地标，与雪梅院落二选一避免建筑过重。",
        },
        {
            "id": "SN-02", "name": "露天雪松暖汤池", "scale_tier": "主地标",
            "intent": "蒸汽缭绕的 2×2 雪松暖汤池，配雪松遮风、门廊暖灯与石阶，极具冬谷特色。",
            "compatible_regions": ["snow"],
            "members": [
                ("s74_snow_hero_cedar_warm_tub", "primary", [0, 0], [0, 0], False),
                ("spruce", "secondary", [2, 0], [-6, 2], False),
                ("s74_snow_hero_bath_steps", "ground_low", [0, 2], [6, -10], True),
                ("s74_snow_hero_warm_porch_lamp", "accent", [2, 2], [-4, -8], False),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "medium", "note": "汤池高 115px，结构紧致（4×3），容易放入弯道外侧。"},
            "placement_rules": "可与 SN-01 温泉馆隔路呼应，也可独立承担中小图温泉主题。",
        },
        {
            "id": "SN-03", "name": "金星圣诞树节庆簇", "scale_tier": "次景群",
            "intent": "高大金星树（88高）领衔，高低错落搭配小金星树（55高）、小雪松（48高）与暖灯，突出冬雪节日感。",
            "compatible_regions": ["snow"],
            "members": [
                ("star", "primary", [0, 0], [0, 0], False),
                ("littleStar", "accent", [2, 0], [-6, 8], False),
                ("littlePine", "accent", [2, 1], [-6, 0], False),
                ("s74_snow_hero_warm_porch_lamp", "accent", [0, 2], [8, -8], False),
                ("s74_snow_sprite_007", "ground_low", [1, 2], [0, -8], True),
            ],
            "dynamic_hooks": [
                {"type": "snow_squirrel_pad", "asset": "res://assets/garden_guard_s7_4/snow/props/s74_g250_red_squirrel.png", "offset_cells": [1, 2], "note": "树簇前雪坡松鼠短跳点"},
            ],
            "occlusion": {"level": "low", "note": "树冠呈锥形留白多，禁止排成直线栅栏，保持三角高低差。"},
            "placement_rules": "3×3 节日亮点组，每张冬图推荐安排 1–2 簇错落分布。",
        },
        {
            "id": "SN-04", "name": "雪梅篱笆冬庭院", "scale_tier": "主地标",
            "intent": "4×2 粉白雪梅院墙主景，配倒木、暖灯与小雪丛，呈现典雅冬院风貌。",
            "compatible_regions": ["snow"],
            "members": [
                ("s74_snow_sprite_005", "primary", [0, 0], [0, 0], False),
                ("s5_scene_wet_log", "accent", [0, 2], [8, -8], False),
                ("s74_snow_hero_warm_porch_lamp", "accent", [2, 2], [0, -8], False),
                ("s74_snow_sprite_011", "ground_low", [3, 2], [-4, -8], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "medium", "note": "宽 187px 但高仅 101px，横向舒展不挡纵深视线。"},
            "placement_rules": "4×3 院落主景，适合横向长直道北侧。",
        },
        {
            "id": "SN-05", "name": "高杉雪松松鼠林", "scale_tier": "边景林群",
            "intent": "修长雪杉（2×3）、雪松（2×2）、小雪松与雪灌木构成三层针叶林，是红松鼠跳跃核心活动区。",
            "compatible_regions": ["snow"],
            "members": [
                ("s74_snow_sprite_016", "primary", [0, 0], [0, 0], False),
                ("spruce", "secondary", [2, 1], [-6, 0], False),
                ("littlePine", "accent", [2, 0], [-4, 10], False),
                ("s74_snow_sprite_034", "secondary", [0, 3], [6, -10], False),
            ],
            "dynamic_hooks": [
                {"type": "snow_squirrel_jump", "asset": "res://assets/garden_guard_s7_4/snow/props/s74_g250_red_squirrel.png", "offset_cells": [2, 2], "note": "松鼠树间长/短跳锚点（实装需避开战斗密集区）"},
            ],
            "occlusion": {"level": "medium", "note": "高杉高 137px 但窄瘦（63px），适合放外围偏角营造林冠天际线。"},
            "placement_rules": "4×5 或紧凑 4×3 林群，配合既有 s7_snow_squirrel.gd 动态重算落点。",
        },
        {
            "id": "SN-06", "name": "霜枝红果背风岩", "scale_tier": "次景群",
            "intent": "挂霜红果树映衬大块雪岩与积雪灌木，用一抹暖红点亮冬雪冷色调。",
            "compatible_regions": ["snow"],
            "members": [
                ("s74_snow_hero_frosted_berry_tree", "primary", [0, 0], [0, 0], False),
                ("s74_snow_hero_snow_rock", "secondary", [2, 0], [-4, 6], False),
                ("s74_snow_sprite_034", "secondary", [1, 2], [2, -6], False),
                ("s74_snow_sprite_011", "ground_low", [0, 2], [8, -8], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "雪岩圆矮，仅红果树略高（112px），整体通透。"},
            "placement_rules": "4×4 暖色点缀组，适合放在反攻窝点（Q04）对面山坡。",
        },
        {
            "id": "SN-07", "name": "岩角暖灯石阶歇处", "scale_tier": "紧凑岛",
            "intent": "积雪岩配暖光门灯、低矮石阶与雪堆底饰，适合贴近路旁作暖色视觉路标。",
            "compatible_regions": ["snow"],
            "members": [
                ("s74_snow_hero_snow_rock", "primary", [0, 0], [0, 0], False),
                ("s74_snow_hero_warm_porch_lamp", "accent", [2, 0], [-6, 8], False),
                ("s74_snow_hero_bath_steps", "ground_low", [0, 2], [6, -10], True),
                ("s74_snow_sprite_007", "ground_low", [2, 1], [-6, 2], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "全组高度 ≤69px，暖灯在雪地极醒目而不抢路标。"},
            "placement_rules": "3×3 紧凑岛，安全放置在弯道外缘。",
        },
        {
            "id": "SN-08", "name": "小星杉雪丘点景", "scale_tier": "紧凑岛",
            "intent": "小金星树、小雪松与圆雪灌木组成的 2×2 微型节庆岛，专配高密路网窄空地。",
            "compatible_regions": ["snow"],
            "members": [
                ("littleStar", "primary", [0, 0], [4, 0], False),
                ("littlePine", "secondary", [1, 0], [-4, 4], False),
                ("s74_snow_sprite_007", "ground_low", [0, 1], [6, -10], True),
                ("s74_snow_sprite_011", "ground_low", [1, 1], [-4, -10], True),
            ],
            "dynamic_hooks": [
                {"type": "snow_squirrel_pad", "asset": "res://assets/garden_guard_s7_4/snow/props/s74_g250_red_squirrel.png", "offset_cells": [1, 1], "note": "小型松鼠暂歇雪丘"},
            ],
            "occlusion": {"level": "low", "note": "小树高度仅 48–55px，零遮挡压力。"},
            "placement_rules": "2×2 微型岛，避免所有雪树堆在边框形成厚墙。",
        },
    ],

    "ancient": [
        {
            "id": "AN-01", "name": "盘错古根抱铭碑", "scale_tier": "主地标",
            "intent": "3×2 巨型盘错古根怀抱刻纹苔碑，脚边丛生蘑菇蕨与古苔地被，确立远古森林苍老气韵。",
            "compatible_regions": ["ancient"],
            "members": [
                ("s74_ancient_hero_ancient_roots", "primary", [0, 0], [0, 0], False),
                ("s74_ancient_hero_moss_marker", "accent", [3, 1], [-8, 2], False),
                ("s74_ancient_fern_caps", "accent", [3, 0], [-6, 8], False),
                ("s74_ancient_hero_tiny_ground_cover", "ground_low", [1, 2], [0, -10], True),
            ],
            "dynamic_hooks": [
                {"type": "ancient_fog_ribbon", "asset": "res://assets/garden_guard_s7_4/atmosphere/low_fog_ribbon_01.png", "offset_cells": [1, 2], "note": "古根低雾飘带锚点"},
            ],
            "occlusion": {"level": "low", "note": "古根高 103px 轮廓清晰，无过大上方透明盲区。"},
            "placement_rules": "4×3 古森标志性主景，适合长路弯心或外沿开阔地。",
        },
        {
            "id": "AN-02", "name": "青芽古石遗迹门", "scale_tier": "主地标",
            "intent": "3×2 长出嫩芽的古石拱门配苔石与藤蔓旧陶罐，远观极具遗迹仪式感。",
            "compatible_regions": ["ancient"],
            "members": [
                ("s74_ancient_sprout_gate", "primary", [0, 0], [0, 0], False),
                ("s74_ancient_hero_moss_stone", "secondary", [3, 0], [-6, 6], False),
                ("s74_ancient_ivy_urns", "accent", [0, 2], [8, -8], False),
                ("s74_ancient_hero_tiny_ground_cover", "ground_low", [2, 2], [0, -8], True),
            ],
            "dynamic_hooks": [
                {"type": "ancient_fog_ribbon", "asset": "res://assets/garden_guard_s7_4/atmosphere/low_fog_ribbon_02.png", "offset_cells": [1, 2], "note": "遗门脚下薄雾"},
            ],
            "occlusion": {"level": "medium", "note": "严禁将遗迹拱门正对路端摆放以免被玩家误读成出怪口！须至少远离道路端点 2 格。"},
            "placement_rules": "5×3 遗迹主地标，保持朝向面向开阔草坪留白。",
        },
        {
            "id": "AN-03", "name": "青玉藏殿苔灯庭", "scale_tier": "主地标",
            "intent": "2×2 青玉藏殿旁立石雕苔灯与平滑苔石，底饰青蕨点缀，雅致肃穆。",
            "compatible_regions": ["ancient"],
            "members": [
                ("s74_ancient_hero_jade_archive", "primary", [0, 0], [0, 0], False),
                ("s74_ancient_moss_lamp", "secondary", [2, 0], [-4, 4], False),
                ("s74_ancient_hero_moss_stone", "secondary", [0, 2], [4, -6], False),
                ("s74_ancient_hero_tiny_ground_cover", "ground_low", [2, 2], [-4, -8], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "藏殿 112×101px 轮廓规整，易于控制点击边界。"},
            "placement_rules": "4×4 遗迹庭院，与 Q03 多路古森气氛高度契合。",
        },
        {
            "id": "AN-04", "name": "残垣断墙苔蕨带", "scale_tier": "边景林群",
            "intent": "5×2 舒展石砌残墙带起藤蔓陶罐、菌蕨与矮苔石，勾勒遗迹长边层次而非厚实墙垛。",
            "compatible_regions": ["ancient"],
            "members": [
                ("s74_ancient_sprite_016", "primary", [0, 0], [0, 0], False),
                ("s74_ancient_ivy_urns", "accent", [1, 2], [0, -8], False),
                ("s74_ancient_fern_caps", "accent", [3, 2], [0, -8], False),
                ("s74_ancient_sprite_003", "ground_low", [4, 2], [-6, -8], True),
            ],
            "dynamic_hooks": [
                {"type": "ancient_fog_ribbon", "asset": "res://assets/garden_guard_s7_4/atmosphere/low_fog_ribbon_03.png", "offset_cells": [2, 1], "note": "残墙长廊薄雾"},
            ],
            "occlusion": {"level": "low", "note": "残墙极矮（74px），横贯 5 格却几乎不遮挡后方任何单位。"},
            "placement_rules": "5×3 横向遗迹带，优先布置在棋盘上下长边留白区。",
        },
        {
            "id": "AN-05", "name": "古祭石盆汲水庭", "scale_tier": "主地标",
            "intent": "3×2 青苔雕纹祭水石盆配石灯与旧陶罐，构建幽静遗迹水庭。",
            "compatible_regions": ["ancient"],
            "members": [
                ("s74_ancient_ritual_basin", "primary", [0, 0], [0, 0], False),
                ("s74_ancient_moss_lamp", "secondary", [3, 0], [-6, 4], False),
                ("s74_ancient_ivy_urns", "accent", [0, 2], [8, -8], False),
                ("s74_ancient_hero_tiny_ground_cover", "ground_low", [2, 2], [0, -8], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "石盆圆润不高（99px），四周视野通透。"},
            "placement_rules": "5×3 水庭主景，适合与古根错位构成古森双重心。",
        },
        {
            "id": "AN-06", "name": "苔石断层菌蕨坡", "scale_tier": "次景群",
            "intent": "三组不同形态苔岩（001 / 007 / hero_moss_stone）叠落成自然岩坡，配蘑菇蕨点缀。",
            "compatible_regions": ["ancient", "forest"],
            "members": [
                ("s74_ancient_sprite_001", "primary", [0, 0], [0, 0], False),
                ("s74_ancient_sprite_007", "secondary", [2, 0], [-6, 4], False),
                ("s74_ancient_fern_caps", "accent", [0, 2], [8, -8], False),
                ("s74_ancient_sprite_003", "ground_low", [1, 2], [0, -8], True),
                ("s74_ancient_hero_tiny_ground_cover", "ground_low", [2, 2], [-4, -8], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "全组高度 ≤75px，零视线遮挡。"},
            "placement_rules": "4×3 岩坡自然群，适合补足三路地图外围空白。",
        },
        {
            "id": "AN-07", "name": "铭石古灯迷雾角", "scale_tier": "次景群",
            "intent": "苔灯、长条石刻断块（2×1）与古铭碑围合出充满叙事感的小型遗迹角。",
            "compatible_regions": ["ancient"],
            "members": [
                ("s74_ancient_moss_lamp", "primary", [0, 0], [0, 0], False),
                ("s74_ancient_sprite_002", "secondary", [2, 0], [-4, 8], False),
                ("s74_ancient_hero_moss_marker", "accent", [2, 1], [-4, 0], False),
                ("s74_ancient_hero_tiny_ground_cover", "ground_low", [0, 2], [8, -8], True),
            ],
            "dynamic_hooks": [
                {"type": "ancient_fog_ribbon", "asset": "res://assets/garden_guard_s7_4/atmosphere/low_fog_ribbon_01.png", "offset_cells": [1, 1], "note": "石碑迷雾点"},
            ],
            "occlusion": {"level": "low", "note": "整体轻巧低矮（≤81px），不阻挡近旁脚格操作。"},
            "placement_rules": "4×3 遗迹小景，易插入中等弯角。",
        },
        {
            "id": "AN-08", "name": "旧陶苔碑遗迹空地", "scale_tier": "紧凑岛",
            "intent": "仅占 3 格零散小件的微型遗迹空地（旧陶罐 + 苔碑 + 蘑菇蕨 + 矮苔石），专治古森高密三路窄岛。",
            "compatible_regions": ["ancient"],
            "members": [
                ("s74_ancient_ivy_urns", "primary", [0, 0], [4, 2], False),
                ("s74_ancient_hero_moss_marker", "secondary", [1, 0], [-4, 2], False),
                ("s74_ancient_fern_caps", "accent", [0, 1], [4, -4], False),
                ("s74_ancient_sprite_003", "ground_low", [1, 1], [-4, -4], True),
            ],
            "dynamic_hooks": [],
            "occlusion": {"level": "low", "note": "高度 ≤48px，极度通透，绝不封死 Q03 关键三路交火位。"},
            "placement_rules": "2×2 遗迹微岛，保障古森三路高密地图仍保留完整遗址韵味。",
        },
    ],
}


def resolve_asset(region, alias):
    reg_art = CATALOG["regions"][region]["art"]
    if alias in reg_art:
        a = reg_art[alias]
        return a["path"], a["display_size"], a["footprint"], a.get("b2_role", "prop")
    # Fallback search across decor_alias_by_path
    for path, al in CATALOG.get("decor_alias_by_path", {}).items():
        if al == alias:
            disp, fp = DECOR_DISPLAY.get(alias, ([32, 32], [1, 1]))
            return path, disp, fp, "decor"
    raise KeyError(f"Asset alias {alias!r} not found in catalog for region {region!r}")


def main():
    regions_out = {}
    all_clusters = []
    verified_paths = set()

    for reg, recipes in RECIPES_RAW.items():
        reg_cat = CATALOG["regions"][reg]
        built = []
        for r in recipes:
            members_out = []
            solid_coords = set()
            all_coords = set()
            for alias, role, off_c, off_px, is_low in r["members"]:
                asset_path, disp_sz, fp_wh, b2_role = resolve_asset(reg, alias)
                disk_file = ROOT / "game" / asset_path[6:]
                assert disk_file.is_file(), f"Missing real PNG on disk: {disk_file}"
                verified_paths.add(asset_path)

                dx, dy = off_c
                nx, ny = fp_wh
                cells = [(dx + ix, dy + iy) for iy in range(ny) for ix in range(nx)]
                if not is_low:
                    overlap = solid_coords & set(cells)
                    assert not overlap, f"Intra-cluster solid overlap in {r['id']} ({alias}): {overlap}"
                    solid_coords.update(cells)
                all_coords.update(cells)

                members_out.append({
                    "role": role,
                    "asset_alias": alias,
                    "asset_path": asset_path,
                    "b2_role": b2_role,
                    "display_size": [round(disp_sz[0], 2), round(disp_sz[1], 2)],
                    "footprint_cells_wh": [0, 0] if is_low else [nx, ny],
                    "visual_span_cells_wh": [nx, ny],
                    "solid_cells_count": 0 if is_low else nx * ny,
                    "deployable_overlay": is_low,
                    "relative_offset_cells": [dx, dy],
                    "relative_offset_px": off_px,
                    "z_layer": "ground" if is_low else "solid",
                })

            # Verify dynamic hook asset files if they start with res://
            for hk in r["dynamic_hooks"]:
                if str(hk.get("asset", "")).startswith("res://"):
                    hp = ROOT / "game" / hk["asset"][6:]
                    assert hp.is_file(), f"Missing dynamic hook PNG: {hp}"
                    verified_paths.add(hk["asset"])

            max_x = max(x for x, _ in all_coords) + 1
            max_y = max(y for _, y in all_coords) + 1
            cluster_doc = {
                "id": r["id"],
                "region": reg,
                "region_name": REGION_NAMES[reg],
                "name": r["name"],
                "scale_tier": r["scale_tier"],
                "composition_intent": r["intent"],
                "members": members_out,
                "total_solid_cells": len(solid_coords),
                "bounding_cells_wh": [max_x, max_y],
                "min_clear_area_wh": [max_x + 1, max_y + 1] if r["scale_tier"] == "主地标" else [max_x, max_y],
                "compatible_regions": r["compatible_regions"],
                "dynamic_hooks": r["dynamic_hooks"],
                "occlusion_risk": r["occlusion"],
                "placement_rules": r["placement_rules"],
            }
            built.append(cluster_doc)
            all_clusters.append(cluster_doc)

        regions_out[reg] = {
            "region": reg,
            "region_no": reg_cat["region_no"],
            "region_name": REGION_NAMES[reg],
            "background": reg_cat["background"],
            "home_default": CATALOG["homes"][f"s74_landmark_home_{reg}_default"]["views"]["west"]["path"],
            "mood": REGION_META[reg]["mood"],
            "anti_clutter_guideline": REGION_META[reg]["anti_clutter"],
            "cluster_count": len(built),
            "clusters": built,
        }

    payload = {
        "schema": "m45-gemini.six-zone-b2-clusters/1.0",
        "based_on": "tools/m45_scene_catalog.json (read-only real B2 assets, unchanged display_size & footprint)",
        "notice": "本库全部引用项目现有真实素材，未新增未经授权原画，未改动资产登记；供 DOT 未来扩充 B2 景群语义配方读取。",
        "summary": {
            "regions": len(regions_out),
            "total_clusters": len(all_clusters),
            "clusters_per_region": {k: v["cluster_count"] for k, v in regions_out.items()},
            "unique_verified_real_pngs": len(verified_paths),
        },
        "regions": regions_out,
    }
    OUT_JSON.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("SCENE LIBRARY SUMMARY:", json.dumps(payload["summary"], ensure_ascii=False))
    print(f"Wrote {OUT_JSON.relative_to(ROOT)} ({OUT_JSON.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
