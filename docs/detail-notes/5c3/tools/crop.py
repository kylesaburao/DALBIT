"""crop.py SRC.svg OUT.png FLOOR x0 y0 x1 y1 px_per_stud

Crop a plan region (plan coordinates) from a render_plan.py sheet SVG through
headless Chrome. FLOOR is "main" or "lower". The sheet's plan origins and
scales come from render_plan.py's drawing (main plan at (150, 290), 4.5 px per
stud; lower plan at (1450, 250), 2.75 px per stud); re-check them there if the
sheet layout changes. Scratch files go to a work/ folder beside this script.
"""
import os, re, subprocess, sys

SHEET = {"main": (150, 290, 4.5), "lower": (1450, 250, 2.75)}
PLATE = 240  # plan y is flipped on the sheet across the plate depth

src, out, floor = sys.argv[1], sys.argv[2], sys.argv[3]
x0, y0, x1, y1, ppx = map(float, sys.argv[4:9])
ox, oy, sc = SHEET[floor]
s = open(src).read()
vx = ox + x0 * sc; vy = oy + (PLATE - y1) * sc; vw = (x1 - x0) * sc; vh = (y1 - y0) * sc
W, H = int((x1 - x0) * ppx), int((y1 - y0) * ppx)
t = re.sub(r'<svg [^>]*>', f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="{vx:.2f} {vy:.2f} {vw:.2f} {vh:.2f}">', s, count=1)
work = os.path.join(os.path.dirname(os.path.abspath(__file__)), "work")
os.makedirs(work, exist_ok=True)
svgp = os.path.join(work, os.path.basename(out) + ".svg")
open(svgp, "w").write(t)
chrome = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
subprocess.run([chrome, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--user-data-dir={work}/chrome",
                f"--window-size={W},{H}", f"--screenshot={os.path.abspath(out)}", f"file://{svgp}"], capture_output=True, timeout=90)
print(out, W, H, os.path.exists(out))
