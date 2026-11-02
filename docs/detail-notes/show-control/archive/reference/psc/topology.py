"""Explicit geometry-based pairing and nonnegative graph-distance waves."""
from __future__ import annotations
from dataclasses import dataclass
import heapq
import math
from .assignment import solve_optional
from .geometry import Vec3, dot, norm, reflect, sub, unit


@dataclass(frozen=True)
class Site:
    id: str
    position: Vec3
    compatibility: str = "head"


def mirror_pairs(sites: list[Site], plane_point: Vec3 = (0,0,0), normal: Vec3 = (1,0,0),
                 center_tolerance: float = 1e-5, maximum_mismatch: float = 2.0) -> tuple[list[tuple[str,str]],list[str]]:
    """Bipartite optimal matching on opposite sides; center and unmatched stay solo.

    Geometry is from the complete logical manifest, never the streamed subset.
    Mismatch cost is reflected Euclidean distance; compatibility is exact here.
    """
    if len({s.id for s in sites}) != len(sites) or center_tolerance < 0 or maximum_mismatch <= 0:
        raise ValueError("Invalid pairing input")
    n = unit(normal)
    left, right, solo = [], [], []
    for site in sorted(sites, key=lambda s:s.id):
        d = dot(sub(site.position,plane_point),n)
        if d < -center_tolerance:
            left.append(site)
        elif d > center_tolerance:
            right.append(site)
        else:
            solo.append(site.id)
    costs=[]
    for a in left:
        reflected=reflect(a.position,plane_point,n)
        row=[]
        for b in right:
            d=norm(sub(reflected,b.position))
            row.append(d if a.compatibility==b.compatibility and d<=maximum_mismatch else None)
        costs.append(row)
    selected=solve_optional(costs,maximum_mismatch+1e-6)
    used=set()
    pairs=[]
    for a,j in zip(left,selected):
        if j is None:
            solo.append(a.id)
        else:
            used.add(j)
            pairs.append((a.id,right[j].id))
    solo.extend(b.id for j,b in enumerate(right) if j not in used)
    return sorted(pairs),sorted(solo)


def graph_distances(node_count: int, edges: list[tuple[int,int,float]], source: int) -> list[float]:
    """Undirected Dijkstra. Disconnected nodes remain infinity and are not fired."""
    if not 0<=source<node_count:
        raise ValueError("Invalid source")
    adjacency=[[] for _ in range(node_count)]
    for a,b,w in edges:
        if not 0<=a<node_count or not 0<=b<node_count or w<0 or not math.isfinite(w):
            raise ValueError("Invalid edge")
        adjacency[a].append((b,w));adjacency[b].append((a,w))
    distance=[math.inf]*node_count;distance[source]=0.0
    heap=[(0.0,source)]
    while heap:
        cost,node=heapq.heappop(heap)
        if cost!=distance[node]:
            continue
        for neighbor,weight in adjacency[node]:
            value=cost+weight
            if value<distance[neighbor]:
                distance[neighbor]=value
                heapq.heappush(heap,(value,neighbor))
    return distance
