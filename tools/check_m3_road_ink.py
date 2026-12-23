"""Read-only preflight of first-batch visual edges (no Godot, saves or imports).
The native renderer/visual QA is still required. Unknown layouts fail closed.
"""
import ast
import json
import re
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def preflight():
    src = (ROOT / "game/tests/m3_map_blueprints.gd").read_text(encoding="utf8")
    specs = json.loads(src.split("const SAMPLES = ", 1)[1].split("static func", 1)[0].strip().replace(",\n}", "\n}"))
    import copy
    specs["S3i"] = copy.deepcopy(specs["S3"])
    specs["S3i"]["paths"][0][0] = [1, 2]
    specs["S3i"]["edges"][0] = "interior"
    old = (ROOT / "game/tests/m1_g134_layout.gd").read_text(encoding="utf8")
    match = re.search(r"const NEW_PATHS\s*(?::=|=)\s*(\[.*?\])\s*\nconst", old, re.S)
    if match:
        specs["S0"] = {"paths": ast.literal_eval(match.group(1)), "edges": ["west", "west"]}
    out = {}
    for label, row in specs.items():
        adj, directed = defaultdict(set), set()
        es = set()
        for points in row["paths"]:
            for (x, y), (xx, yy) in zip(points, points[1:]):
                dx, dy = (xx > x) - (xx < x), (yy > y) - (yy < y)
                assert (abs(dx) + abs(dy)) == 1
                while (x, y) != (xx, yy):
                    a = (x, y)
                    x, y = x + dx, y + dy
                    b = (x, y)
                    adj[a].add(b)
                    adj[b].add(a)
                    es.add(tuple(sorted([a, b])))
                    directed.add((a, b))

        def across(a, b):
            if len(adj[a]) == 2:
                return next(i for i in adj[a] if i != b)
            c = (2 * a[0] - b[0], 2 * a[1] - b[1])
            return c if c in adj[a] else None

        drawn, runs = [], []
        for first_pass in (True, False):
            for a0 in sorted(adj):
                for b0 in sorted(adj[a0]):
                    a, b = a0, b0
                    if first_pass and across(a, b) is not None:
                        continue
                    run = [a]
                    while (key := tuple(sorted([a, b]))) not in drawn:
                        drawn.append(key)
                        run.append(b)
                        n = across(b, a)
                        if n is None:
                            break
                        a, b = b, n
                    if len(run) > 1:
                        runs.append(run)
        assert len(drawn) == len(es) and set(drawn) == es
        for pts, side in zip(row["paths"], row["edges"]):
            x, y = pts[0]
            if side == "interior":
                assert 0 < x < 14 and 0 < y < 7
                assert ((x - 1, y), (x, y)) not in directed
                continue
            dx, dy = pts[1][0] - x, pts[1][1] - y
            assert {"west": x == 0 and dx > 0, "east": x == 14 and dx < 0,
                    "south": y == 7 and dy < 0, "north": y == 0 and dy > 0}[side]
        out[label] = {"undirected_edges": len(es), "ribbons": len(runs),
                      "edge_inlets": sum(s != "interior" for s in row["edges"]),
                      "interior_inlets": row["edges"].count("interior")}
    return out


if __name__ == "__main__":
    print(json.dumps(preflight(), ensure_ascii=False, indent=2))
