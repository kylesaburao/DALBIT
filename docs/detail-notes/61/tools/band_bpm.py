"""The BPM of band logs that are not in Kit.

    python3 -I docs/detail-notes/61/tools/band_bpm.py <csv>...

Per log it prints the length (s, the last row's t) and the tempo line exactly as track_analysis.py's report prints it
("tempo: derived ... BPM ..., constant | drifting knots"). All math is track_analysis.py's own (loaded from its path),
run with Kit's tempo range, beat and bar counts and quiet floor; the log's track key need not be in Kit.
"""

import contextlib
import importlib.util
import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ANALYSIS_PATH = os.path.join(HERE, "..", "..", "show-control", "tools", "track_analysis.py")
TEMPO_PREFIX = "  tempo:"
MIN_ROWS = 2


def load_analysis():
    spec = importlib.util.spec_from_file_location("track_analysis", ANALYSIS_PATH)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def tempo_line(ta, kit: dict, path: str, rows: list) -> str:
    key = os.path.splitext(os.path.basename(path))[0]
    labels = {v: v for v in ta.names("SECTION_LABEL")}
    reasons = {v: v for v in ta.names("REASON")}
    curve_names = list(ta.names("CURVE"))
    analysis = ta.analyse(key, rows, kit, labels, reasons, curve_names, ta.curve_field_value(curve_names, "Energy"))
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        ta.report(analysis, {**kit, "tempo": {}, "cues": {}}, labels)
    for line in out.getvalue().splitlines():
        if line.startswith(TEMPO_PREFIX):
            return line.strip()
    sys.exit("band_bpm.py: track_analysis.py's report printed no tempo line for " + path)


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit("usage: python3 -I docs/detail-notes/61/tools/band_bpm.py <csv>...")
    ta = load_analysis()
    kit = ta.kit_values()
    for path in sys.argv[1:]:
        rows, skipped = ta.load_log(path)
        if len(rows) < MIN_ROWS:
            print("WARN %s: fewer than %d usable rows (%d lines skipped), no tempo" % (path, MIN_ROWS, skipped))
            continue
        print("%s: length %.1f s" % (os.path.basename(path), rows[-1][0]))
        print("  " + tempo_line(ta, kit, path, rows))


if __name__ == "__main__":
    main()
