#!/usr/bin/env python3
"""Validate this planning artifact. No production motion validation is implied."""
from __future__ import annotations
import hashlib
import json
import math
from pathlib import Path
import re
import sys
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]
FAILURES: list[str] = []
CHECKS = 0


def check(condition: bool, message: str) -> None:
    global CHECKS
    CHECKS += 1
    if not condition:
        FAILURES.append(message)


def load(path: Path) -> dict:
    def reject(token: str) -> None:
        raise ValueError(f"Nonfinite JSON value {token}")
    return json.loads(path.read_text(encoding="utf-8"), parse_constant=reject)


def unique(records: list[dict], label: str, field: str = "id") -> None:
    ids = [r[field] for r in records]
    check(len(ids) == len(set(ids)), f"{label}: duplicate {field}")


def acyclic(parents: dict, label: str) -> None:
    for start in parents:
        seen: set[str] = set()
        current = start
        while current is not None:
            check(current not in seen, f"{label}: cycle from {start}")
            if current in seen:
                break
            seen.add(current)
            check(current in parents, f"{label}: absent target {current}")
            if current not in parents:
                break
            current = parents[current]


def strict(values: list[float]) -> bool:
    return all(b > a for a, b in zip(values, values[1:]))


def main() -> int:
    data = {p.name: load(p) for p in sorted((ROOT / "examples").glob("*.json"))}
    schema_names = {
        "venue": "venue", "track_analysis": "track-analysis", "preset_library": "preset-library",
        "show_score": "show-score", "transport": "transport", "command": "control-command",
        "quality_policy": "quality-policy", "bound_plan": "bound-plan",
    }
    try:
        from jsonschema import Draft202012Validator
    except ImportError:
        Draft202012Validator = None
    schema_report = {"available": Draft202012Validator is not None, "schemas_checked": 0,
                     "documents_checked": 0, "errors": [], "skipped": []}
    validators = {}
    for p in sorted((ROOT / "schemas").glob("*.schema.json")):
        schema = load(p)
        if Draft202012Validator is not None:
            try:
                Draft202012Validator.check_schema(schema)
                validators[p.stem.removesuffix(".schema")] = Draft202012Validator(schema)
                schema_report["schemas_checked"] += 1
            except Exception as exc:
                FAILURES.append(f"Schema {p.name}: {exc}")
    for name, document in data.items():
        kind = document.get("kind")
        if kind in schema_names and Draft202012Validator is not None:
            errors = sorted(validators[schema_names[kind]].iter_errors(document), key=lambda e: str(e.path))
            for error in errors:
                message = f"{name} at {list(error.path)}: {error.message}"
                schema_report["errors"].append(message)
                FAILURES.append(message)
            schema_report["documents_checked"] += 1
        elif kind in schema_names:
            schema_report["skipped"].append(name)
        else:
            check(name == "hash-golden-vectors.json", f"Unmapped example: {name}")

    venues = {}
    for name, d in data.items():
        if d.get("kind") != "venue":
            continue
        venues[d["venue_id"]] = d
        unique(d["zones"], name + " zones")
        unique(d["fixtures"], name + " fixtures")
        unique(d["fixtures"], name + " bindings", "binding_key")
        zones = {z["id"] for z in d["zones"]}
        acyclic({z["id"]: z["parent_id"] for z in d["zones"]}, name + " parent graph")
        for fixture in d["fixtures"]:
            label = f"{name}:{fixture['id']}"
            check(fixture["zone_id"] in zones, label + " invalid zone")
            check(abs(sum(v * v for v in fixture["rotation_xyzw"]) - 1) < 1e-8, label + " rotation not unit")
            if "aim" in fixture["capabilities"]:
                check("motion" in fixture, label + " no motion bounds")
            if "motion" in fixture:
                motion = fixture["motion"]
                for key in ("pan_range_rad", "tilt_range_rad"):
                    check(motion[key][0] <= motion[key][1], label + " inverted range")
                for key in ("max_velocity_rad_s", "max_acceleration_rad_s2", "max_jerk_rad_s3"):
                    if key in motion:
                        check(motion[key] > 0, label + " nonpositive bound")
            if fixture["family"] == "laser":
                check("ray_array" in fixture["capabilities"], label + " laser lacks rays capability")
            if fixture["family"] == "pixel_panel":
                check("pixel_field" in fixture["capabilities"], label + " panel lacks field capability")

    track = data["track-synthetic.json"]
    beats = track["beat_times_s"]
    check(strict(beats), "Beat knots not strictly ordered")
    check(0 <= beats[0] < beats[-1] <= track["duration_s"], "Beat knots outside duration")
    unique(track["sections"], "sections")
    unique(track["events"], "events")
    check(strict([x["start_beat"] for x in track["meter_segments"]]), "Meter segments unordered")
    check(all(a["end_s"] <= b["start_s"] for a, b in zip(track["sections"], track["sections"][1:])), "Sections overlap")
    for section in track["sections"]:
        check(0 <= section["start_s"] < section["end_s"] <= track["duration_s"], "Invalid section interval")
    for name, curve in track["curves"].items():
        check(len(curve["times_s"]) == len(curve["values"]), f"Curve {name}: lengths differ")
        check(strict(curve["times_s"]), f"Curve {name}: unordered knots")
        check(0 <= curve["times_s"][0] <= curve["times_s"][-1] <= track["duration_s"], f"Curve {name}: duration")
        check(all(v is None or math.isfinite(v) for v in curve["values"]), f"Curve {name}: invalid numeric")
    for event in track["events"]:
        check(0 <= event["time_s"] <= track["duration_s"], "Event outside track")

    library = data["presets.json"]
    unique(library["presets"], "presets")
    presets = {p["id"]: p for p in library["presets"]}
    acyclic({p["id"]: p["fallback"] for p in library["presets"]}, "preset fallbacks")
    for preset in presets.values():
        check(preset["heads"]["base"] <= preset["heads"]["peak"], f"{preset['id']}: base above peak")
        check(preset["heads"]["period_beats"] > 0, "Invalid motion period")
    score = data["show-score.json"]
    check(score["track_id"] == track["track_id"], "Score track mismatch")
    check(score["analysis_revision"] == track["analysis_revision"], "Score analysis revision mismatch")
    check(score["preset_revision"] == library["revision"], "Score preset revision mismatch")
    unique(score["cues"], "cues")
    for cue in score["cues"]:
        check(cue["preset_id"] in presets, "Missing preset")
        check(0 <= cue["start_beat"] < cue["end_beat"] <= len(beats) - 1, "Cue out of range")
    check(all(a["end_beat"] == b["start_beat"] for a, b in zip(score["cues"], score["cues"][1:])), "Example score gaps/overlaps")
    check(score["cues"][0]["start_beat"] == 0 and score["cues"][-1]["end_beat"] == len(beats) - 1, "Example score coverage")
    check(sum(presets[c["preset_id"]]["rare"] for c in score["cues"]) <= 1, "Example rare budget exceeded")

    bound = data["bound-plan-draft.json"]
    venue = venues[bound["venue_id"]]
    ids = {f["id"] for f in venue["fixtures"]}
    groups = {g["id"]: g for g in bound["groups"]}
    unique(bound["groups"], "bound groups")
    for group in groups.values():
        check(set(group["members"]) <= ids, "Bound group has unknown member")
        check(len(set(group["members"])) == len(group["members"]), "Bound group duplicates")
    for binding in bound["bindings"]:
        check(binding["group_id"] in groups, "Missing binding group")
        check(binding["cue_id"] in {c["id"] for c in score["cues"]}, "Missing binding cue")
        check(len(binding["phase_offsets"]) == len(groups[binding["group_id"]]["members"]), "Phase count mismatch")
    check(bound["validation"]["status"] == "draft" and not bound["validation"]["motion_validated"], "Draft example misrepresented")

    sys.path.insert(0, str(ROOT / "reference"))
    from psc.clock import keyed_u32
    for row in data["hash-golden-vectors.json"]["vectors"]:
        check(keyed_u32(*row["fields"]) == row["u32"], "Golden hash mismatch")
        check(row["unit"] == row["u32"] / 4294967296.0, "Golden unit mismatch")

    link_count = 0
    for path in ROOT.rglob("*.md"):
        # Code blocks may contain example placeholders rather than real links.
        text = re.sub(r"```.*?```", "", path.read_text(), flags=re.S)
        for match in re.finditer(r"!?\[[^\]]*\]\(([^\s)]+)(?:\s+[^)]*)?\)", text):
            target = match.group(1)
            if re.match(r"^[a-zA-Z][a-zA-Z0-9+.-]*:", target) or target.startswith("#"):
                continue
            clean = unquote(target.split("#", 1)[0])
            if not clean:
                continue
            link_count += 1
            check((path.parent / clean).exists(), f"Broken link {path.relative_to(ROOT)} -> {target}")

    reports = ROOT / "validation"
    reports.mkdir(exist_ok=True)
    (reports / "schema-validation.json").write_text(json.dumps(schema_report, indent=2) + "\n")
    audit = {"status": "passed" if not FAILURES else "failed", "checks": CHECKS,
             "local_markdown_links_checked": link_count, "schema_validation": schema_report,
             "semantic_scope": ["unique identities", "zone/fallback acyclicity", "unit rotations", "motion bounds",
                                "beat/curve order", "cue references and coverage", "rare scene count", "draft status", "golden hashes"],
             "limitations": ["No production motion feasibility validation", "No Roblox runtime or final-frame accessibility test"],
             "venues": [{"id": v["venue_id"], "devices": len(v["fixtures"]),
                         "logical_rays": sum(f.get("ray_count", 0) for f in v["fixtures"]),
                         "logical_pixels": sum(f.get("pixel_count", 0) for f in v["fixtures"])} for v in venues.values()],
             "failures": FAILURES}
    (reports / "artifact-audit.json").write_text(json.dumps(audit, indent=2) + "\n")
    print(json.dumps({"status": audit["status"], "checks": CHECKS,
                      "schemas": schema_report["schemas_checked"], "documents": schema_report["documents_checked"],
                      "links": link_count, "failures": FAILURES}, indent=2))
    return 1 if FAILURES else 0

if __name__ == "__main__":
    raise SystemExit(main())
