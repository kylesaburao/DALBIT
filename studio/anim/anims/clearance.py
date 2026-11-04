"""The arm IK's clearance terms in numpy: for a batch of points (a forearm's centreline and hand, for each trial arm
the solve tries at once), each point's weighted intrusion into each of a fixed list of boxes. It gives the same floats
as rig.box_distance_in followed by `weight * max(0.0, limit - distance)`, bit for bit: only elementwise float64
operations, in the pure-Python order, with no matrix product or reduction (which could reorder a sum or fuse a
multiply and an add). The only freedoms it takes are ones the result cannot see: the sign of a zero before abs(),
and which of two equal values a minimum keeps."""
import numpy as np


class BoxTests:
    """A fixed list of boxes, each (limit, Rt, p, centre, half): the clearance `limit` a point keeps from the box, the
    box frame's transposed rotation Rt and its origin p, and the box's centre and half size in that frame. weight
    scales every intrusion (rig.CLEAR_WEIGHT)."""

    def __init__(self, boxes, weight):
        self.weight = weight
        self.count = len(boxes)
        self.limit = np.array([b[0] for b in boxes], dtype=np.float64)
        self.rt = np.array([b[1] for b in boxes], dtype=np.float64).reshape(self.count, 3, 3)
        self.origin = np.array([b[2] for b in boxes], dtype=np.float64).reshape(self.count, 3)
        self.centre = np.array([b[3] for b in boxes], dtype=np.float64).reshape(self.count, 3)
        self.half = np.array([b[4] for b in boxes], dtype=np.float64).reshape(self.count, 3)

    def intrusions(self, points):
        """For points (a list of 3-tuples), a (len(points), box count) array: row i holds point i's weighted
        intrusion into each box, in the boxes' order."""
        pts = np.array(points, dtype=np.float64).reshape(len(points), 1, 3)
        d0 = pts[:, :, 0] - self.origin[:, 0]
        d1 = pts[:, :, 1] - self.origin[:, 1]
        d2 = pts[:, :, 2] - self.origin[:, 2]
        rt, centre, half = self.rt, self.centre, self.half
        a0 = np.abs((rt[:, 0, 0] * d0 + rt[:, 0, 1] * d1 + rt[:, 0, 2] * d2) - centre[:, 0])
        a1 = np.abs((rt[:, 1, 0] * d0 + rt[:, 1, 1] * d1 + rt[:, 1, 2] * d2) - centre[:, 1])
        a2 = np.abs((rt[:, 2, 0] * d0 + rt[:, 2, 1] * d1 + rt[:, 2, 2] * d2) - centre[:, 2])
        h0, h1, h2 = half[:, 0], half[:, 1], half[:, 2]
        o0, o1, o2 = a0 - h0, a1 - h1, a2 - h2
        o0 = np.where(o0 > 0.0, o0, 0.0)
        o1 = np.where(o1 > 0.0, o1, 0.0)
        o2 = np.where(o2 > 0.0, o2, 0.0)
        outside = (o0 != 0.0) | (o1 != 0.0) | (o2 != 0.0)
        distance = np.where(outside, np.sqrt(o0 * o0 + o1 * o1 + o2 * o2),
                            -np.minimum(np.minimum(h0 - a0, h1 - a1), h2 - a2))
        gap = self.limit - distance
        return self.weight * np.where(gap > 0.0, gap, 0.0)
