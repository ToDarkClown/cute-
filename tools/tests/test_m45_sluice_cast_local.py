"""Proof of the conservative label search envelope using native integer rounding.
The native Q05/Q13 mechanism probe separately compares the actual GDScript.
"""
import math
import random
import unittest


def rnd(x):
    return math.floor(x + .5) if x >= 0 else math.ceil(x - .5)


def clamp(x, lo, hi):
    return max(lo, min(x, hi))


def intersects(a, b):
    return a[0] < b[0] + b[2] and a[0] + a[2] > b[0] and a[1] < b[1] + b[3] and a[1] + a[3] > b[1]


def candidates(head, w):
    for width in [w, 18.0]:
        for lift in [0., 19., 36.]:
            for dx in [0., -7., 7.]:
                x = rnd(clamp(head[0] + dx - width * .5, 8, 952 - width))
                y = rnd(clamp(head[1] - 21. - lift, 9, 511))
                yield x, y, width, 18.


def bounds(head, w):
    wide = max(w, 18.)
    x = rnd(clamp(head[0]-7.-wide*.5, 8, 952-wide))
    y = rnd(clamp(head[1]-57., 9, 511))
    right = rnd(clamp(head[0]+7.-wide*.5, 8, 952-wide)) + wide
    bottom = rnd(clamp(head[1]-21., 9, 511)) + 18.
    return x - .5, y - .5, right - x + 1., bottom - y + 1.


def search(rows, occupied):
    return next((r for r in rows if not any(intersects(r, b) for b in occupied)), None)


class LocalCastEnvelope(unittest.TestCase):
    def test_dense_fractional_and_edges(self):
        rng = random.Random(20261225)
        for _ in range(720):
            w = rng.choice([18., 34., 48., 72., 112., 113.25, 34.5])
            head = rng.choice([
                (rng.uniform(-44, 1004), rng.uniform(-50, 590)),
                (rng.randint(-44, 1004) + .5, rng.randint(-50, 590) + .5),
            ])
            rows = list(candidates(head, w))
            broad = bounds(head, w)
            occ = [(0., 0., 58., 63.), (742., 0., 218., 58.)]
            occ.extend((rng.uniform(-96, 980), rng.uniform(-72, 540),
                        rng.uniform(1, 162), rng.uniform(1, 163)) for _ in range(rng.randrange(40)))
            # Test exact edge contact plus around-candidate slivers in addition
            # to randomly distributed guardians, enemy heads and objective HUDs.
            for x, y, sw, sh in rows[::3]:
                for tx in [x - 1., x + sw]:
                    occ.append((tx + rng.uniform(-.25, .25), y, .5, sh))
            nearby = [r for r in occ if intersects(r, broad)]
            self.assertEqual(search(rows, occ), search(rows, nearby))
            for rect in rows:
                self.assertTrue(all(r in nearby for r in occ if intersects(rect, r)))


if __name__ == "__main__":
    unittest.main()

