"""crop.py SRC.svg OUT.png x0 y0 x1 y1 px_per_stud : crop the lower plan (plan coords) via headless Chrome."""
import re, subprocess, sys, os
src, out = sys.argv[1], sys.argv[2]
x0, y0, x1, y1, ppx = map(float, sys.argv[3:8])
ox, oy, sc = 1450, 250, 2.75
s = open(src).read()
vx = ox + x0 * sc; vy = oy + (240 - y1) * sc; vw = (x1 - x0) * sc; vh = (y1 - y0) * sc
W, H = int((x1 - x0) * ppx), int((y1 - y0) * ppx)
t = re.sub(r'<svg [^>]*>', f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="{vx:.2f} {vy:.2f} {vw:.2f} {vh:.2f}">', s, count=1)
work = os.path.join(os.path.dirname(os.path.abspath(__file__)), "work")
svgp = os.path.join(work, os.path.basename(out) + ".svg")
open(svgp, "w").write(t)
chrome = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
subprocess.run([chrome, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--user-data-dir={work}/chrome",
                f"--window-size={W},{H}", f"--screenshot={os.path.abspath(out)}", f"file://{svgp}"], capture_output=True, timeout=90)
print(out, W, H, os.path.exists(out))
