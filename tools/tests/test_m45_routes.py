"""Real A4.1-backed M4/M5 offline route geometry; no Godot, graphical assets, saves or economy."""
import json
import sys
import unittest
from collections import Counter
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from m45_contract import BRIEFS,brief_for,stream
from m45_route_geometry import W,H,Rejected,add,bends,cell,components,expand,fingerprint,man,xy
from m45_routes import generate

class RouteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.raw={}
        for q in ("Q01","Q02","Q03"):
            b=brief_for(q);seed=stream(b["seed"],q,"route")
            cls.raw[q]=(b,seed,generate(b,seed))
    def test_original_lineage_finite_failure_and_budgets(self):
        for q,(b,s,z) in self.raw.items():
            with self.subTest(q=q):
                self.assertEqual(27,len(z["source_audit"]["variants_per_family"]))
                self.assertEqual("A4.1",z["source_audit"]["version"])
                self.assertEqual(24,len(z["routes"]));self.assertEqual(0,z["shortfall"])
                self.assertEqual(z["attempts"],24+len(z["rejections"]))
                self.assertLessEqual(z["attempts"],z["attempt_limit"])
                self.assertTrue(all(e["code"] and e["family"] and e["seed"]==s for e in z["rejections"]))
                self.assertEqual(len({r["fingerprint"] for r in z["routes"]}),24)
                self.assertGreater(len({r["family"] for r in z["routes"]}),4)
                mouths=Counter(len(r["mouths"]) for r in z["routes"])
                self.assertEqual(mouths,Counter({v:12 for v in b["mouth_range"]}))
    def test_geometry_replay_absolute_edges_not_adjacencies(self):
        for q,(_,_,z) in self.raw.items():
            for r in z["routes"]:
                with self.subTest(q=q,id=r["id"]):
                    lanes=[[tuple(p) for p in rows] for rows in r["expanded"]]
                    self.assertEqual([expand(p) for p in r["paths"]],lanes)
                    self.assertEqual(fingerprint(lanes),r["fingerprint"])
                    edges={tuple(e) for e in r["edges"]}
                    self.assertEqual(edges,{(cell(a),cell(b)) for l in lanes for a,b in zip(l,l[1:])})
                    self.assertEqual(sorted({cell(p) for l in lanes for p in l}),r["road_cells"])
                    self.assertTrue(all((b,a) not in edges and man(xy(a),xy(b))==1 for a,b in edges))
                    self.assertEqual(r["lengths"],[len(l)-1 for l in lanes])
                    self.assertTrue(all(m["initial_straight"]>=2 for m in r["mouths"]))
                    self.assertTrue(all(l[-1]==xy(r["terminal_cell"]) for l in lanes))
                    self.assertTrue(all(xy(f) in l[1:-1] for f,l in zip(r["facility_cells"],lanes)))
                    self.assertTrue(all(man(xy(a),xy(b))>=3 for i,a in enumerate(r["facility_cells"]) for b in r["facility_cells"][i+1:]))
                    end=xy(r["terminal_cell"]);home=xy(r["home_cell"])
                    d={"west":(1,0),"east":(-1,0),"north":(0,1),"south":(0,-1)}[r["home_facing"]]
                    if r["home_spur"]:
                        self.assertEqual(end,home);self.assertEqual(add(xy(r["home_junction"]),d),end)
                        self.assertTrue(all(l[-2]==xy(r["home_junction"]) for l in lanes))
                    else:self.assertEqual(add(end,d),home)
                    if q=="Q03":
                        self.assertGreaterEqual(r["common_tail_steps"],2)
                        self.assertTrue(r["junctions"]);self.assertGreaterEqual(max(r["lengths"])-min(r["lengths"]),5)
                        self.assertGreaterEqual(max(r["lengths"])/min(r["lengths"]),1.22)
                    if q=="Q02":
                        p=r["outpost"];lane=lanes[p["lane"]];s=p["at_steps"];i=int(s)
                        self.assertEqual(lane[i][1],lane[i+1][1])
                        self.assertEqual(lane[i][0]-lane[i+1][0],p["face"])
                        self.assertGreaterEqual(p["progress"],.40);self.assertLessEqual(p["progress"],.60)
                        self.assertEqual(p["policy"],"route-middle-v1")
                        self.assertLess(p["distance_px"],1800)
                        self.assertTrue(set(p["approach_feet"])-set(p["guard_feet"]))
                        early=lane[2:int(s)-2]
                        self.assertTrue(all(any(man(xy(k),at)==1 for at in early) for k in p["approach_feet"]))
                        self.assertAlmostEqual(p["progress"]*(len(lane)-1)*56,p["distance_px"])
                        self.assertEqual(p["point"],[60+(lane[i][0]+(s-i)*-p["face"])*56,88+lane[i][1]*56])
                        self.assertTrue(p["guard_feet"])
    def test_canonical_mirror_translate_lane_relabel_and_shuffled_anchors(self):
        lanes=[expand([(0,1),(5,1),(5,4)]),expand([(5,0),(5,4)])]
        shifted=[[(9-x,y+2) for x,y in l] for l in reversed(lanes)]
        self.assertEqual(fingerprint(lanes),fingerprint(shifted))
        self.assertEqual(fingerprint(lanes),fingerprint([expand([(0,1),(2,1),(5,1),(5,4)]),lanes[1]]))
        self.assertNotEqual(fingerprint(lanes),fingerprint([lanes[0],expand([(4,0),(5,0),(5,4)])]))
    def test_outpost_needs_two_free_fronts_after_seals_and_large_boxes(self):
        from m45_generate import require_frontline_seat
        square_cases=0
        for r in self.raw["Q02"][2]["routes"]:
            post=r["outpost"]
            grass=set(range(W*H))-set(r["road_cells"])-{r["home_cell"]}
            scene={"free_cells":sorted(grass),"solid":[]}
            g={"kind":"outpost","boxes":{},"seals":[],"outpost":post}
            require_frontline_seat(g,r,scene)
            with self.assertRaisesRegex(ValueError,"OUTPOST_SIDE"):
                require_frontline_seat(dict(g,seals=post["guard_feet"]),r,scene)
            with self.assertRaisesRegex(ValueError,"OUTPOST_APPROACH"):
                require_frontline_seat(dict(g,seals=post["approach_feet"]),r,scene)
            # A real 2x2, not its anchor, can consume the last pre-contact defender tile.
            approach=set(post["approach_feet"]);flank=set(post["guard_feet"])
            squares=[[i,i+1,i+W,i+W+1] for i in range(W*(H-1)) if i%W<W-1]
            cases=[(sq,k) for sq in squares if set(sq)<=grass and flank-set(sq)
                   for k in sq[1:] if k in approach and sq[0] not in approach]
            if not cases:continue
            sq,k=cases[0];square_cases+=1
            one_free=dict(scene,blocked_click_cells=sorted(approach-{k}))
            require_frontline_seat(g,r,one_free)
            with self.assertRaisesRegex(ValueError,"OUTPOST_APPROACH"):
                require_frontline_seat(dict(g,boxes={"hay":sq[0]},box_footprints={"hay":sq}),r,one_free)
        self.assertGreater(square_cases,0)
    def test_split_and_false_gate_rejected(self):
        # Roads traverse the same initial edge then fork to two different endpoints.
        with self.assertRaises(Rejected) as err:
            components([expand([(0,1),(6,1),(6,5),(12,5)]),expand([(1,0),(1,1),(2,1),(2,5),(12,5)])])
        self.assertEqual(err.exception.code,"GEOM_REVERSE_OR_SPLIT")
    def test_same_seed_order_and_other_seed(self):
        for q,(b,s,z) in self.raw.items():
            same=generate(b,s)
            self.assertEqual(json.dumps(z,sort_keys=True),json.dumps(same,sort_keys=True))
            other=generate(b,s+1,3)
            self.assertNotEqual([v["fingerprint"] for v in z["routes"][:3]],[v["fingerprint"] for v in other["routes"]])
    def test_reject_unapproved_goal_or_unbounded_input(self):
        b,seed,_=self.raw["Q01"]
        for k in (0,25):
            with self.assertRaises(ValueError):generate(b,seed,k)
        with self.assertRaises(ValueError):generate(dict(b,goal_kind="undefined_unapproved_goal"),seed,1)
if __name__=="__main__":unittest.main()

