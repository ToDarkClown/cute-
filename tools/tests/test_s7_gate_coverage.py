"""Synthetic witnesses for the independent gate geometry oracle (no player state)."""
import random,sys,unittest
from pathlib import Path
P=Path(__file__).resolve().parents[1];sys.path.insert(0,str(P))
import audit_s7_gate_coverage as g
class GateGeometry(unittest.TestCase):
    def test_inside_clipped_and_tangent(self):
        self.assertEqual(g.in_disk((0,0),5,((-9,3),(9,3))),(-4,4))
        self.assertIsNone(g.in_disk((0,0),5,((-9,5),(9,5))))
        self.assertEqual(g.in_disk((0,0),5,((-9,5),(9,5)),True),(0,0))
        self.assertIsNone(g.in_disk((0,0),5,((-9,6),(9,6)),True))
    def test_reverse_edges_are_not_shared(self):
        forward=g.unit_edges([(0,0),(2,0)]);reverse=g.unit_edges([(2,0),(0,0)])
        self.assertFalse(set(forward)&set(reverse))
    def test_ignore_nonroad_free_disk_expansion(self):
        # Pad at (0,0), max range 52, "nearby" primary street actually 60 px away.
        primary=((60,0),(60,56))
        self.assertIsNone(g.in_disk((0,0),52,primary,True))
        self.assertEqual(g.covered([(0,((64,0),(64,56)))],(0,0),52,[],18),(0,0))
    def test_parallel_capsule_tangent_and_gap(self):
        target=((-20,10),(20,10));source=((-5,0),(5,0))
        self.assertEqual(g.capsule(target,source,10),(-5,5))
        self.assertIsNone(g.capsule(target,source,9))
        self.assertEqual(g.capsule(((-20,6),(20,6)),source,10),(-13,13))
    def test_perpendicular_capsule(self):
        self.assertEqual(g.capsule(((-20,0),(20,0)),((2,3),(2,10)),5),(-2,6))
        self.assertEqual(g.capsule(((-20,4),(20,4)),((2,3),(2,10)),5),(-3,7))
    def test_point_explosion(self):
        self.assertEqual(g.capsule(((-20,0),(20,0)),((0,3),(0,3)),5),(-4,4))
    def test_longest_run_across_turn_and_shared_gap(self):
        a=((0,0),(56,0));b=((56,0),(56,56))
        self.assertEqual(g.covered([(0,a),(1,b)],(50,10),200),(100,112))
        self.assertEqual(g.covered([(0,a),(3,b)],(50,10),200),(100,56))
        self.assertEqual(g.covered([(0,a[::-1]),(3,b[::-1])],(50,10),200),(100,56))
    def test_capsules_against_dense_independent_sampling(self):
        rng=random.Random(44721)
        def dist2(p,s):
            a,b=s;dx,dy=b[0]-a[0],b[1]-a[1];t=max(0,min(1,((p[0]-a[0])*dx+(p[1]-a[1])*dy)/(dx*dx+dy*dy)))
            return (p[0]-a[0]-t*dx)**2+(p[1]-a[1]-t*dy)**2
        for i in range(120):
            y=rng.randint(-25,25);e=((-30,y),(30,y));a=rng.randint(-30,30);b=rng.randint(-25,25)
            s=((a,b),(a+rng.randint(1,20),b)) if i%2 else ((a,b),(a,b+rng.randint(1,20)))
            r=rng.randint(1,30);hit=g.capsule(e,s,r)
            exact=hit[1]-hit[0] if hit else 0
            calc=sum(dist2((-30+(j+.5)*.1,y),s)<=r*r for j in range(600))*.1
            self.assertLessEqual(abs(exact-calc),.101)
    def test_matrix_for_oriented_shared_tail(self):
        f=[1,1]; a=[[0,1],f]; b=[[1,0],f]
        n=[[1,2],[3,2],[3,1],[4,1]]; s=[[2,1],[3,1],[4,1]]
        l,other,common=g.split({'recipe':{'sluice_fork':f,'variants':[{'paths':[a+n,b+n,a+s,b+s]}]}})
        self.assertEqual([len(x)for x in l],[4,2]);self.assertEqual(common,1)
        self.assertEqual(len(other),3)
if __name__=='__main__':unittest.main()
