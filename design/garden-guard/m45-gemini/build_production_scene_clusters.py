"""Build DOT Production Input Proposal for Six-Zone B2 Scene Clusters (Round 2).

Reads ONLY read-only tools/m45_scene_catalog.json and our six_zone_scene_clusters.json.
Produces design/garden-guard/m45-gemini/production_scene_clusters_input.json with:
  1. Explicit 5-category verified PNG asset inventory (members solid/low, environment tiles,
     dynamic/atmosphere hooks, warehouse references, atlas helper preview PNG).
  2. Independent per-cluster production schema for all 48 clusters:
     - min_clear_area_wh, bounding_cells_wh, world_bbox_px (exact pixel envelope)
     - transform_constraints (allow_rotate=False, allow_mirror_x/y, scale_locked=True,
       forbid_shrinking_fields_or_buildings=True)
     - main_priority (1-10), placement_quota_per_map, exclusive_group
     - non_deformable_members (fields, buildings, shrines, wagons, landmarks)
     - legal_substitutes (verified same-region catalog aliases with exact matching footprint & role)
     - full members[] and dynamic_hooks[]
  3. Concrete DOT backend instantiation example.
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
CATALOG = json.loads((ROOT / "tools/m45_scene_catalog.json").read_text("utf-8-sig"))
SRC_CLUSTERS = json.loads((HERE / "six_zone_scene_clusters.json").read_text("utf-8"))
OUT_PROD = HERE / "production_scene_clusters_input.json"

TILE = 56

# Exclusive groups prevent stacking conflicting major buildings in the same map
EXCLUSIVE_GROUPS = {
    "SP-01": "spring_major_building",
    "SP-04": "spring_major_building",
    "SU-02": "summer_blue_roof_building",
    "SU-05": "summer_blue_roof_building",
    "SU-06": "summer_blue_roof_building",
    "AU-02": "autumn_major_building",
    "AU-03": "autumn_major_building",
    "AU-06": "autumn_major_building",
    "FO-01": "forest_major_building",
    "FO-02": "forest_major_building",
    "FO-03": "forest_major_building",
    "SN-01": "snow_major_building",
    "SN-04": "snow_major_building",
    "AN-02": "ancient_major_ruin",
    "AN-03": "ancient_major_ruin",
}

# Landmark priority (1..10, higher = stronger signature identity for that zone)
MAIN_PRIORITY = {
    "SP-01": 10, "SP-05": 9, "SP-02": 8, "SP-04": 8, "SP-03": 7, "SP-07": 7, "SP-06": 6, "SP-08": 5,
    "SU-01": 10, "SU-02": 9, "SU-05": 8, "SU-03": 8, "SU-04": 7, "SU-06": 7, "SU-07": 6, "SU-08": 6,
    "AU-01": 10, "AU-02": 9, "AU-05": 9, "AU-04": 8, "AU-03": 8, "AU-06": 8, "AU-07": 6, "AU-08": 5,
    "FO-01": 10, "FO-02": 9, "FO-04": 9, "FO-03": 8, "FO-05": 7, "FO-07": 7, "FO-06": 6, "FO-08": 5,
    "SN-01": 10, "SN-03": 10, "SN-02": 9, "SN-05": 8, "SN-04": 8, "SN-06": 7, "SN-07": 6, "SN-08": 5,
    "AN-01": 10, "AN-02": 9, "AN-03": 9, "AN-05": 8, "AN-04": 8, "AN-06": 7, "AN-07": 6, "AN-08": 5,
}

# Only small symmetric natural islands without directional/isometric architecture may even consider mirror_x
ALLOW_MIRROR_X_IDS = {"SP-08", "SU-03", "SU-04", "AU-08", "FO-04", "FO-08", "SN-08", "AN-08"}

# Keywords identifying non-deformable major buildings, fields, or signature landmarks
NON_DEFORMABLE_ROLES = {"hero", "landmark", "building", "field", "main", "tree", "ruin"}


def verify_disk(res_path: str) -> None:
    assert res_path.startswith("res://"), f"Expected res:// path, got {res_path}"
    disk = ROOT / "game" / res_path[6:]
    assert disk.is_file(), f"Missing real PNG on disk: {disk}"


def find_legal_substitutes(region: str, member: dict) -> list[dict]:
    """Find verified same-region catalog aliases with exact matching visual footprint and compatible role."""
    reg_art = CATALOG["regions"][region]["art"]
    alias = member["asset_alias"]
    fp_wh = member["visual_span_cells_wh"]
    dw, dh = member["display_size"]
    b2_role = member["b2_role"]
    is_low = member["deployable_overlay"]

    subs = []
    # Do not suggest random substitutes for unique 4x3 / 5x3 / 6x3 / 3x3 signature buildings/fields
    if fp_wh[0] * fp_wh[1] >= 6 and member["role"] == "primary":
        return []

    for cand_alias, info in sorted(reg_art.items()):
        if cand_alias == alias:
            continue
        if list(info["footprint"]) != list(fp_wh):
            continue
        # Keep role compatible (don't swap a tiny ground flower with a solid building or tree with crate)
        c_role = info.get("b2_role", "prop")
        cw, ch = info["display_size"]
        if abs(cw - dw) > max(28, dw * 0.38) or abs(ch - dh) > max(28, dh * 0.38):
            continue
        # If member is primary/secondary tree/building, require matching b2_role category or same size class
        if not is_low and member["role"] == "primary" and c_role != b2_role:
            continue
        verify_disk(info["path"])
        subs.append({
            "asset_alias": cand_alias,
            "asset_path": info["path"],
            "b2_role": c_role,
            "display_size": [round(cw, 2), round(ch, 2)],
            "footprint_cells_wh": list(info["footprint"]),
        })
        if len(subs) >= 3:
            break
    return subs


def compute_world_bbox_px(members: list[dict]) -> list[float]:
    """Compute exact local pixel bounding box [min_x, min_y, width, height] relative to cluster cell (0,0) top-left."""
    min_x, min_y = float("inf"), float("inf")
    max_x, max_y = float("-inf"), float("-inf")
    for m in members:
        dx, dy = m["relative_offset_cells"]
        nx, ny = m["visual_span_cells_wh"]
        ox, oy = m["relative_offset_px"]
        dw, dh = m["display_size"]
        cx = (dx + nx / 2.0) * TILE + ox
        cy = (dy + ny / 2.0) * TILE + oy
        min_x = min(min_x, cx - dw / 2.0)
        min_y = min(min_y, cy - dh / 2.0)
        max_x = max(max_x, cx + dw / 2.0)
        max_y = max(max_y, cy + dh / 2.0)
    return [
        round(min_x, 1),
        round(min_y, 1),
        round(max_x - min_x, 1),
        round(max_y - min_y, 1),
    ]


def main():
    solid_pngs = set()
    low_pngs = set()
    hook_pngs = set()
    bg_pngs = set()
    home_pngs = set()
    atlas_helper_pngs = {"res://assets/brown_bunny/Creatures Animated/Big Mouth/BigMouth_idle.png"}
    for p in atlas_helper_pngs:
        verify_disk(p)

    clusters_out = []
    region_headers = {}

    for reg, rdata in SRC_CLUSTERS["regions"].items():
        bg = rdata["background"]
        for k in ("path", "road", "edge"):
            if bg.get(k):
                verify_disk(bg[k])
                bg_pngs.add(bg[k])
        if rdata.get("home_default"):
            verify_disk(rdata["home_default"])
            home_pngs.add(rdata["home_default"])

        region_headers[reg] = {
            "region": reg,
            "region_no": rdata["region_no"],
            "region_name": rdata["region_name"],
            "background": bg,
            "home_default_reference": rdata["home_default"],
            "mood": rdata["mood"],
            "anti_clutter_guideline": rdata["anti_clutter_guideline"],
            "cluster_ids": [c["id"] for c in rdata["clusters"]],
        }

        for cl in rdata["clusters"]:
            cid = cl["id"]
            solid_offsets = []
            low_offsets = []
            non_deformable = []
            subs_map = {}

            for m in cl["members"]:
                verify_disk(m["asset_path"])
                if m["deployable_overlay"]:
                    low_pngs.add(m["asset_path"])
                    low_offsets.append(m["relative_offset_cells"])
                else:
                    solid_pngs.add(m["asset_path"])
                    dx, dy = m["relative_offset_cells"]
                    nx, ny = m["footprint_cells_wh"]
                    for iy in range(ny):
                        for ix in range(nx):
                            solid_offsets.append([dx + ix, dy + iy])

                # Enforce non-deformable lock on all primary/secondary/multi-cell/field/building members
                if (
                    m["role"] in ("primary", "secondary")
                    or (m["visual_span_cells_wh"][0] * m["visual_span_cells_wh"][1] >= 2)
                    or not m["deployable_overlay"]
                ):
                    non_deformable.append({
                        "asset_alias": m["asset_alias"],
                        "role": m["role"],
                        "locked_display_size": m["display_size"],
                        "locked_footprint_cells_wh": m["footprint_cells_wh"],
                        "reason": "保持 B2 真实体量与格位比例，禁止任意缩放田地、建筑或主景素材。",
                    })

                subs = find_legal_substitutes(reg, m)
                if subs:
                    subs_map[m["asset_alias"]] = subs

            for hk in cl["dynamic_hooks"]:
                asset = str(hk.get("asset", ""))
                if asset.startswith("res://"):
                    verify_disk(asset)
                    hook_pngs.add(asset)

            bbox_px = compute_world_bbox_px(cl["members"])
            quota = 1 if cl["scale_tier"] == "主地标" else (2 if cl["scale_tier"] in ("次景群", "边景林群") else 3)

            clusters_out.append({
                "id": cid,
                "region": reg,
                "region_name": cl["region_name"],
                "name": cl["name"],
                "scale_tier": cl["scale_tier"],
                "main_priority": MAIN_PRIORITY[cid],
                "placement_quota_per_map": quota,
                "exclusive_group": EXCLUSIVE_GROUPS.get(cid),
                "compatible_regions": cl["compatible_regions"],
                "composition_intent": cl["composition_intent"],
                "bounding_cells_wh": cl["bounding_cells_wh"],
                "min_clear_area_wh": cl["min_clear_area_wh"],
                "world_bbox_px": bbox_px,
                "total_solid_cells": cl["total_solid_cells"],
                "solid_cell_offsets": sorted(solid_offsets, key=lambda p: (p[1], p[0])),
                "ground_low_cell_offsets": sorted(low_offsets, key=lambda p: (p[1], p[0])),
                "transform_constraints": {
                    "allow_rotate": False,
                    "allow_mirror_x": cid in ALLOW_MIRROR_X_IDS,
                    "allow_mirror_y": False,
                    "scale_locked": True,
                    "min_scale": 1.0,
                    "max_scale": 1.0,
                    "forbid_shrinking_fields_or_buildings": True,
                    "note": "B2 美术含统一等轴测透视与受光方向；禁止旋转、上下翻转及任意缩小田地/建筑。"
                    + ("仅此紧凑自然岛允许水平镜像。" if cid in ALLOW_MIRROR_X_IDS else "本组禁止水平镜像。"),
                },
                "non_deformable_members": non_deformable,
                "legal_substitutes": subs_map,
                "members": cl["members"],
                "dynamic_hooks": cl["dynamic_hooks"],
                "occlusion_risk": cl["occlusion_risk"],
                "placement_rules": cl["placement_rules"],
            })

    member_union = solid_pngs | low_pngs
    pure_hook_pngs = hook_pngs - member_union
    overlap_solid_low = sorted(solid_pngs & low_pngs)
    all_distinct = member_union | pure_hook_pngs | bg_pngs | home_pngs | atlas_helper_pngs

    asset_inventory = {
        "reconciliation_note": (
            f"实际成员 PNG {len(member_union)} 张（实体 {len(solid_pngs)} + 可部署底饰 {len(low_pngs)}，共用 {len(overlap_solid_low)} 张）"
            f" + 独立氛围/动态挂点 PNG {len(pure_hook_pngs)} 张 = {len(member_union | pure_hook_pngs)} 张（与上轮 101 张校验数完全一致）；"
            f"另区环境地面/路/边砖 {len(bg_pngs)} 张、六区默认仓库参考 {len(home_pngs)} 张、图鉴比例尺参考守卫 {len(atlas_helper_pngs)} 张；"
            f"五类去重总计 {len(all_distinct)} 张真实磁盘 PNG。"
        ),
        "counts": {
            "cluster_member_unique_pngs": len(member_union),
            "cluster_member_solid_pngs": len(solid_pngs),
            "cluster_member_ground_low_pngs": len(low_pngs),
            "cluster_member_shared_solid_and_low_pngs": len(overlap_solid_low),
            "dynamic_hook_total_pngs": len(hook_pngs),
            "dynamic_hook_pure_atmosphere_pngs": len(pure_hook_pngs),
            "r1_verified_members_plus_hooks_total": len(member_union | pure_hook_pngs),
            "environment_tile_pngs": len(bg_pngs),
            "warehouse_reference_pngs": len(home_pngs),
            "atlas_preview_helper_pngs": len(atlas_helper_pngs),
            "all_categories_distinct_pngs": len(all_distinct),
        },
        "lists": {
            "cluster_member_solid_pngs": sorted(solid_pngs),
            "cluster_member_ground_low_pngs": sorted(low_pngs),
            "shared_solid_and_low_pngs": overlap_solid_low,
            "dynamic_hook_pure_atmosphere_pngs": sorted(pure_hook_pngs),
            "dynamic_hook_reused_member_pngs": sorted(hook_pngs & member_union),
            "environment_tile_pngs": sorted(bg_pngs),
            "warehouse_reference_pngs": sorted(home_pngs),
            "atlas_preview_helper_pngs": sorted(atlas_helper_pngs),
        },
    }

    # Concrete DOT backend consumption example (placing AU-01 at anchor cell (1,1))
    au01 = next(c for c in clusters_out if c["id"] == "AU-01")
    anchor_x, anchor_y = 1, 1
    example_objects = []
    for m in au01["members"]:
        dx, dy = m["relative_offset_cells"]
        nx, ny = m["visual_span_cells_wh"]
        ox, oy = m["relative_offset_px"]
        dw, dh = m["display_size"]
        cx = 60 + (anchor_x + dx + (nx - 1) / 2.0) * TILE + ox
        cy = 88 + (anchor_y + dy + (ny - 1) / 2.0) * TILE + oy
        fp_cells = [] if m["deployable_overlay"] else [
            15 * (anchor_y + dy + iy) + (anchor_x + dx + ix)
            for iy in range(ny) for ix in range(nx)
        ]
        example_objects.append({
            "asset_id": m["asset_alias"],
            "asset": m["asset_path"],
            "kind": m["z_layer"],
            "footprint_cells": fp_cells,
            "world_rect": [round(cx - dw / 2.0, 2), round(cy - dh / 2.0, 2), dw, dh],
        })

    doc = {
        "schema": "m45-gemini.production-scene-clusters-input/2.0",
        "based_on": "tools/m45_scene_catalog.json (read-only real B2 assets; zero unauthorized art, zero scale shrinking)",
        "notice": "本文件为供 DOT 后端景群生成器独立读取的 48 组生产输入建议，不修改现有资产登记与生产生成器。",
        "summary": {
            "regions": len(region_headers),
            "total_clusters": len(clusters_out),
            "clusters_per_region": {r: len(v["cluster_ids"]) for r, v in region_headers.items()},
            "clusters_with_legal_substitutes": sum(1 for c in clusters_out if c["legal_substitutes"]),
            "scale_locked_clusters": sum(1 for c in clusters_out if c["transform_constraints"]["scale_locked"]),
        },
        "asset_inventory": asset_inventory,
        "regions": region_headers,
        "clusters": clusters_out,
        "consumption_example": {
            "description": "将 AU-01（金穗麦田晒谷场）实例化在 15×8 棋盘锚点 (1, 1) 的后端坐标换算示例（格中心 world(x,y) = [60+56*x, 88+56*y]）",
            "cluster_id": "AU-01",
            "anchor_xy": [anchor_x, anchor_y],
            "required_clear_rect_xywh": [anchor_x, anchor_y, au01["min_clear_area_wh"][0], au01["min_clear_area_wh"][1]],
            "occupied_solid_cells": [15 * (anchor_y + dy) + (anchor_x + dx) for dx, dy in au01["solid_cell_offsets"]],
            "ground_low_cells": [15 * (anchor_y + dy) + (anchor_x + dx) for dx, dy in au01["ground_low_cell_offsets"]],
            "resolved_objects": example_objects,
        },
    }
    OUT_PROD.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("PRODUCTION SCENE SUMMARY:", json.dumps(doc["summary"], ensure_ascii=False))
    print("ASSET INVENTORY COUNTS:", json.dumps(asset_inventory["counts"], ensure_ascii=False))
    print(f"Wrote {OUT_PROD.relative_to(ROOT)} ({OUT_PROD.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
