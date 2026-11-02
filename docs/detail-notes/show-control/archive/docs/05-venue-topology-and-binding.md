# Variable rigs, topology and capability binding

![Hierarchy](../diagrams/04-venue-topology.svg)

## Logical hierarchy

`Venue → region → zone → cluster → fixture → subchannel` permits a stadium, concentric trusses, floor towers, roof rings, moving platforms, LED fascia and remote balconies. Parentage organizes budgets and transforms; it is not required to be the engine Instance hierarchy. A projector is one fixture with a variable ray array. A pixel panel is one fixture with a 1D/2D field, not tens of thousands of independently networked lights.

Each fixture has a stable semantic ID and logical coordinates. Each topology supplies one or more domains: path arclength `u∈[0,1]`, ring phase `θ∈[0,2π)`, surface UV, normalized 3D coordinates, or graph distance. Family policies may use different coordinates for the same object. Author-specified ordering wins when a deliberate stage asymmetry would confuse geometry inference.

## Spatial normalization

For a zone center `c`, orthonormal basis `R` and scale vector `s`, normalized position is `ξ=diag(s)⁻¹Rᵀ(p−c)`. A preset generates targets in this frame, then maps back with `p=c+R diag(s) ξ`. A single global stadium scale is insufficient for balcony heads; use zone focus surfaces and local extents.

Ring phase is `atan2(z−c_z,x−c_x)/(2π) mod 1`. A chase uses *spatial* phase when physically continuous motion is desired, or ordinal rank when equal-duration individual hits are desired. These are distinct settings. Uneven fixture spacing should not accidentally distort a traveling spatial wave. An elliptical formation needs arclength sampling if equal target spacing matters; equal angles cluster targets at high-curvature portions. The reference includes numerical arclength sampling.

For a path, `u_i=(Σ preceding segment lengths+local segment distance)/total_length`. A graph-wave delay can be `δ_i=d_graph(source,i)/v_wave`, with Dijkstra for nonnegative edge lengths. Ring counter-rotation uses opposite temporal signs, not reversed fixture discovery order.

## Stable grouping

Explicit authored groups are strongest. Otherwise deterministic geometry can form banks, mirrored pairs, radial sectors and neighboring clusters. Stable tie-breaking uses ID. Mirror a point about plane `(o,n)` with unit normal:

\[
p'=p-2n[n\cdot(p-o)].
\]

Partition fixtures into positive side, negative side and near-plane center group. Build a bipartite cost matrix only between compatible opposite-side elements. A cost combines reflected spatial distance, mount height/type mismatch and estimated movement cost. Match with dummy unmatched slots. An odd center fixture can be an accent, ambient singleton, or intentionally dark. It must not be assigned to itself as two independent lamps.

Mirror pairing is not appropriate for every rig. Fall back to spatial neighbors, sectors, complementary banks or a single synchronized group. Capability mismatch, missing partners and unreachable targets are reported in the bind report. More fixtures do not force every scene to activate more light.

## Formation slots and allocation

A formation declares a domain, required capability set, target trajectory and slot count policy. Select `K=min(eligible, cap)` with a density policy; `K` may be derived from area, scene budget or authored count, not only fixture percentage. For an enormous stadium, a 50% activation rule may still produce excessive density.

Match fixture `i` to slot `j` using

\[
c_{ij}=w_a\Delta q_{ij}^2+w_t T_{ij}+w_z Z_{ij}+w_o O_{ij}+w_h H_{ij}.
\]

Here angle cost is normalized by axis range, `T` is feasible transition time, `Z` is zone-role mismatch, `O` is approximate visual obstruction, and `H` penalizes changing a prior assignment. Hard incompatible edges are forbidden, not given an ordinary large but accidentally selectable score. The reference adds dummy columns with an explicit unassigned cost.

A rectangular minimum-cost assignment algorithm is appropriate for bounded clusters [S07](22-sources-and-evidence.md#s07). Pairwise beam-crossing penalties are **not** a linear assignment objective: crossing between two chosen edges introduces quadratic coupling. Either allow aesthetically acceptable crossings, use a layered/local heuristic, or solve a small mixed-integer/quadratic problem offline. Do not claim that ordinary Hungarian matching globally avoids crossing beams.

## Stadium complexity

Global dense matching for thousands of fixtures is unnecessary and expensive. Partition by compatible family and spatial zone; prefilter candidate slots using reachability and nearest-neighbor queries. Match bounded groups, reuse assignment templates and cache results by manifest+scene+formation version. A dense `n×m` reference is `O(n²m)` for `n≤m`; the square case is cubic. Memory is `O(nm)`. A full matrix of 4,096 squared float64 entries alone is 128 MiB, before solver overhead.

A proposed cluster size of 16–64 is an initial engineering limit, not a proven optimum. Some formations can use direct order-preserving ring mappings in `O(N)` and need no optimizer. Compile movement-related matching on scene entry, never each render frame.

## Missing/extra equipment

| Available rig | Binding response |
|---|---|
| No fixtures | Valid empty show; audio and semantic consumers continue. |
| One movable light | Solo orbit/pendulum, no fabricated pair. |
| Odd moving-head count | Pair compatible heads, use center/leftover as ambient or accent. |
| No movable lights | Use fixed banks/pixels for rhythmic/ambient roles; omit motion. |
| One projector | Intra-array fan/chase; call-response uses subgroups or other families. |
| Many unequal projectors | Independent normalized ray coordinates, aggregate beam budget. |
| No haze | Preserve shaft renderer if available; no fake density state dependency. |
| No architectural pixels | Substitute fixed washes or leave the ambient role sparse. |
| Mobile mount | Use mount transform at evaluation; constrain derived motion or restrict compatible scenes. |
| Unreachable slot | Reassign, lower formation spread, substitute or omit; report chosen downgrade. |

A topology revision is transactional. Compile and validate the new binding before the switch, retain the old plan until an effective musical boundary, and use a transition that is feasible for surviving fixtures. The compiler must not wait indefinitely for unloaded renderer Instances.
