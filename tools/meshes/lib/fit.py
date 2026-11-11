"""Fit report: an item's mesh box against its parts reference's box, per axis in the item's frame."""
from . import frames

AXES = "xyz"


def report(ctx, mesh_objs, ref_objs):
    """Returns the report text. The mesh box covers the item's meshes (textured, glow and parts-kind); the reference
    box covers the worn pieces (not the stand). Just reported: there is no pass/fail."""
    m_lo, m_hi = frames.bbox_roblox(mesh_objs)
    r_lo, r_hi = frames.bbox_roblox(ref_objs)
    u = ctx.unit
    lines = ["fit %s (item units; unit = %.4g studs)" % (ctx.id, u)]
    if ctx.frame_from:
        lines.append("parts box is %s's (the frame source), not this item's parts" % ctx.frame_from)
    lines += [
             "axis  parts lo..hi (size)            mesh lo..hi (size)             size diff   centre diff"]
    for i, a in enumerate(AXES):
        rs, ms = (r_hi[i] - r_lo[i]) / u, (m_hi[i] - m_lo[i]) / u
        rc, mc = (r_hi[i] + r_lo[i]) / 2 / u, (m_hi[i] + m_lo[i]) / 2 / u
        lines.append("%s     %8.4f..%8.4f (%7.4f)   %8.4f..%8.4f (%7.4f)   %+8.4f    %+8.4f" % (
            a, r_lo[i] / u, r_hi[i] / u, rs, m_lo[i] / u, m_hi[i] / u, ms, ms - rs, mc - rc))
    return "\n".join(lines)
