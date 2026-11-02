"""Regenerate exact technical diagrams from their editable DOT sources."""
from pathlib import Path
import shutil
import subprocess
import sys
root = Path(__file__).resolve().parents[1]
if not shutil.which('dot'):
    sys.exit('Graphviz dot is required only to regenerate; bundled SVG/PNG are ready to view.')
for source in sorted((root/'diagrams').glob('*.dot')):
    for fmt in ('svg','png'):
        subprocess.run(['dot', '-T'+fmt, str(source), '-o', str(source.with_suffix('.'+fmt))], check=True)
print('Rendered diagrams.')
