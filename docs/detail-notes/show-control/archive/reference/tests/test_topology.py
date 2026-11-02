import math
import unittest
from psc.topology import Site,mirror_pairs,graph_distances

class TopologyTests(unittest.TestCase):
    def test_zero(self):
        self.assertEqual(mirror_pairs([]),([],[]))
    def test_one(self):
        self.assertEqual(mirror_pairs([Site('a',(0,3,0))]),([],['a']))
    def test_odd(self):
        sites=[Site('a',(-2,3,0)),Site('b',(2,3,0)),Site('c',(0,3,0))]
        self.assertEqual(mirror_pairs(sites),([('a','b')],['c']))
    def test_asymmetric(self):
        sites=[Site('a',(-2,3,0)),Site('b',(2,3,.2)),Site('c',(3,3,8))]
        self.assertEqual(mirror_pairs(sites),([('a','b')],['c']))
    def test_incompatible(self):
        sites=[Site('a',(-2,3,0),'head'),Site('b',(2,3,0),'fixed')]
        self.assertEqual(mirror_pairs(sites),([],['a','b']))
    def test_order_independent(self):
        sites=[Site('a',(-2,3,0)),Site('b',(2,3,0)),Site('c',(0,3,0))]
        self.assertEqual(mirror_pairs(sites),mirror_pairs(list(reversed(sites))))
    def test_distance_cutoff(self):
        sites=[Site('a',(-2,3,0)),Site('b',(2,3,10))]
        self.assertEqual(mirror_pairs(sites),([],['a','b']))
    def test_graph_shortest_path(self):
        self.assertEqual(graph_distances(4,[(0,1,2),(0,2,1),(2,1,.5)],0),[0,1.5,1,math.inf])
    def test_negative_edge(self):
        with self.assertRaises(ValueError):
            graph_distances(2,[(0,1,-1)],0)
    def test_rotated_plane(self):
        sites=[Site('a',(0,3,-2)),Site('b',(0,3,2))]
        self.assertEqual(mirror_pairs(sites,normal=(0,0,1)),([('a','b')],[]))
