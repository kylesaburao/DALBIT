import random, sys, os
random.seed(2100)
out = sys.argv[1]

# ---------- Restaurant scene ----------
W, H = 1600, 900
s = []
a = s.append
a(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" preserveAspectRatio="xMidYMid slice">')
a('''<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#05070f"/><stop offset=".55" stop-color="#121733"/><stop offset=".85" stop-color="#2a2244"/><stop offset="1" stop-color="#3d2a3e"/></linearGradient>
<pattern id="wa" width="12" height="16" patternUnits="userSpaceOnUse"><rect x="3" y="4" width="4" height="6" fill="#ffcf8f" opacity=".5"/></pattern>
<pattern id="wb" width="9" height="11" patternUnits="userSpaceOnUse"><rect x="2" y="3" width="3" height="4" fill="#a9d8ff" opacity=".42"/></pattern>
<pattern id="wc" width="16" height="10" patternUnits="userSpaceOnUse"><rect x="2" y="3" width="10" height="3" fill="#e9eef7" opacity=".28"/></pattern>
<radialGradient id="glow"><stop offset="0" stop-color="#ffc47e" stop-opacity=".85"/><stop offset=".4" stop-color="#ff9f4a" stop-opacity=".25"/><stop offset="1" stop-color="#ff9f4a" stop-opacity="0"/></radialGradient>
<radialGradient id="pool"><stop offset="0" stop-color="#ffb867" stop-opacity=".35"/><stop offset="1" stop-color="#ffb867" stop-opacity="0"/></radialGradient>
<radialGradient id="ember"><stop offset="0" stop-color="#ff8a3a"/><stop offset=".55" stop-color="#7a240b"/><stop offset="1" stop-color="#151515"/></radialGradient>
<linearGradient id="floor" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2b221b"/><stop offset="1" stop-color="#0f0c0a"/></linearGradient>
<linearGradient id="oak" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#e2cda8"/><stop offset="1" stop-color="#b89a70"/></linearGradient>
<linearGradient id="haze" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3d2a3e" stop-opacity="0"/><stop offset="1" stop-color="#5a3c4a" stop-opacity=".55"/></linearGradient>
</defs>''')
a(f'<rect width="{W}" height="{H}" fill="#121316"/>')
# glass wall area
gx0, gx1, gy0, gy1 = 150, 1450, 60, 560
a(f'<rect x="{gx0}" y="{gy0}" width="{gx1-gx0}" height="{gy1-gy0}" fill="url(#sky)"/>')
# moon
a('<circle cx="1210" cy="150" r="34" fill="#eef2f8" opacity=".9"/><circle cx="1224" cy="142" r="30" fill="#121733"/>')
# skyline layers
def towers(n, ymin, ymax, wmin, wmax, fill, pat, op=1):
    x = gx0 - 20
    while x < gx1:
        w = random.randint(wmin, wmax)
        top = random.randint(ymin, ymax)
        a(f'<rect x="{x}" y="{top}" width="{w}" height="{gy1-top}" fill="{fill}" opacity="{op}"/>')
        a(f'<rect x="{x}" y="{top+8}" width="{w}" height="{gy1-top-8}" fill="url(#{pat})" opacity="{op}"/>')
        if random.random() < .25:
            a(f'<rect x="{x+w//2-1}" y="{top-30}" width="2" height="30" fill="{fill}"/><circle cx="{x+w//2}" cy="{top-31}" r="2.5" fill="#ff5a5a" opacity=".8"/>')
        x += w + random.randint(4, 18)
towers(0, 260, 420, 30, 70, '#141a33', 'wc', .9)
towers(0, 170, 380, 40, 95, '#0e1226', 'wb')
towers(0, 300, 470, 50, 120, '#0a0d1b', 'wa')
a(f'<rect x="{gx0}" y="{gy1-140}" width="{gx1-gx0}" height="140" fill="url(#haze)"/>')
# flying traffic lines
for i in range(14):
    y = random.randint(200, 460); x = random.randint(gx0, gx1-120); l = random.randint(40, 140)
    col = random.choice(['#ffd28a', '#9fd8ff', '#ff7a7a'])
    a(f'<rect x="{x}" y="{y}" width="{l}" height="2" rx="1" fill="{col}" opacity=".55"/>')
# mullions
for i in range(9):
    x = gx0 + i * (gx1 - gx0) / 8
    a(f'<rect x="{x-4:.0f}" y="{gy0}" width="8" height="{gy1-gy0}" fill="#25272b"/>')
a(f'<rect x="{gx0}" y="{gy0+180}" width="{gx1-gx0}" height="4" fill="#25272b"/>')
# ceiling + walls
a(f'<rect x="0" y="0" width="{W}" height="{gy0}" fill="#0d0e10"/>')
a(f'<polygon points="0,0 {gx0},{gy0} {gx0},{gy1} 0,{H}" fill="#1a1b1e"/>')
a(f'<polygon points="{W},0 {gx1},{gy0} {gx1},{gy1} {W},{H}" fill="#1a1b1e"/>')
# wall slats
for i in range(6):
    a(f'<line x1="{20+i*22}" y1="{10+i*6}" x2="{20+i*22}" y2="{H-10-i*50}" stroke="#232428" stroke-width="3"/>')
    a(f'<line x1="{W-20-i*22}" y1="{10+i*6}" x2="{W-20-i*22}" y2="{H-10-i*50}" stroke="#232428" stroke-width="3"/>')
# floor
a(f'<polygon points="0,{H} {gx0},{gy1} {gx1},{gy1} {W},{H}" fill="url(#floor)"/>')
# reflection of skyline on floor
a(f'<rect x="{gx0}" y="{gy1}" width="{gx1-gx0}" height="60" fill="#2a2244" opacity=".25"/>')
# tables: rows with perspective
rows = [(600, .55, [300, 560, 820, 1080, 1300]), (690, .78, [220, 560, 1040, 1380]), (820, 1.1, [120, 620, 1180])]
for y, sc, xs in rows:
    for x in xs:
        tw, th = 230 * sc, 70 * sc
        # pendant
        a(f'<line x1="{x}" y1="0" x2="{x}" y2="{y-260*sc:.0f}" stroke="#3a3a3a" stroke-width="2"/>')
        a(f'<ellipse cx="{x}" cy="{y-250*sc:.0f}" rx="{120*sc:.0f}" ry="{120*sc:.0f}" fill="url(#glow)"/>')
        a(f'<path d="M{x-26*sc:.0f},{y-252*sc:.0f} L{x+26*sc:.0f},{y-252*sc:.0f} L{x+14*sc:.0f},{y-272*sc:.0f} L{x-14*sc:.0f},{y-272*sc:.0f} Z" fill="#B59258"/>')
        a(f'<ellipse cx="{x}" cy="{y+10*sc:.0f}" rx="{tw*.9:.0f}" ry="{th*1.2:.0f}" fill="url(#pool)"/>')
        # chairs
        for dx in (-.42, .42):
            a(f'<rect x="{x+dx*tw-24*sc:.0f}" y="{y-40*sc:.0f}" width="{48*sc:.0f}" height="{60*sc:.0f}" rx="{8*sc:.0f}" fill="#1c1d20"/>')
        # table
        a(f'<rect x="{x-tw/2:.0f}" y="{y-th/2:.0f}" width="{tw:.0f}" height="{th:.0f}" rx="{14*sc:.0f}" fill="url(#oak)"/>')
        a(f'<rect x="{x-tw/2:.0f}" y="{y+th/2-4:.0f}" width="{tw:.0f}" height="{10*sc:.0f}" fill="#8a7050"/>')
        # grill
        a(f'<ellipse cx="{x}" cy="{y:.0f}" rx="{44*sc:.0f}" ry="{22*sc:.0f}" fill="#151515" stroke="#B59258" stroke-width="{5*sc:.1f}"/>')
        a(f'<ellipse cx="{x}" cy="{y:.0f}" rx="{34*sc:.0f}" ry="{16*sc:.0f}" fill="url(#ember)"/>')
        for k in range(-2, 3):
            a(f'<line x1="{x-30*sc:.0f}" y1="{y+k*5*sc:.0f}" x2="{x+30*sc:.0f}" y2="{y+k*5*sc:.0f}" stroke="#2a2a2a" stroke-width="{1.4*sc:.1f}"/>')
        # banchan dishes
        for dx in (-.33, -.22, .22, .33):
            a(f'<ellipse cx="{x+dx*tw:.0f}" cy="{y+6*sc:.0f}" rx="{12*sc:.0f}" ry="{6*sc:.0f}" fill="#efe9df"/>')
            a(f'<ellipse cx="{x+dx*tw:.0f}" cy="{y+5*sc:.0f}" rx="{7*sc:.0f}" ry="{3*sc:.0f}" fill="{random.choice(["#b7412a","#5e7d3a","#c79a3c"])}"/>')
a('</svg>')
open(os.path.join(out, 'scene.svg'), 'w').write('\n'.join(s))

# ---------- Lift cab ----------
s = []; a = s.append
a('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800" width="1200" height="800" preserveAspectRatio="xMidYMid slice">')
a('''<defs>
<linearGradient id="wal" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#2e1c11"/><stop offset=".5" stop-color="#5a3922"/><stop offset="1" stop-color="#2e1c11"/></linearGradient>
<linearGradient id="steel" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#3a3d42"/><stop offset=".5" stop-color="#6c7078"/><stop offset="1" stop-color="#3a3d42"/></linearGradient>
<linearGradient id="ceil" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff2d6"/><stop offset="1" stop-color="#fff2d6" stop-opacity="0"/></linearGradient>
<linearGradient id="flr" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1b1714"/><stop offset="1" stop-color="#0c0a09"/></linearGradient>
</defs>''')
a('<rect width="1200" height="800" fill="#1a120c"/>')
# back wall walnut panels
for i in range(8):
    x = i * 150
    a(f'<rect x="{x+4}" y="60" width="142" height="600" fill="url(#wal)"/>')
    for k in range(6):
        a(f'<path d="M{x+20+k*20},60 Q{x+30+k*20},360 {x+18+k*20},660" stroke="#24160d" stroke-width="1.5" fill="none" opacity=".6"/>')
# brass trims
a('<rect x="0" y="56" width="1200" height="6" fill="#B59258"/><rect x="0" y="656" width="1200" height="6" fill="#B59258"/>')
for i in range(9):
    a(f'<rect x="{i*150-2}" y="60" width="4" height="600" fill="#8d7044"/>')
# handrail
a('<rect x="0" y="430" width="1200" height="14" rx="7" fill="#B59258"/><rect x="0" y="432" width="1200" height="4" rx="2" fill="#e3c88f" opacity=".7"/>')
# door (center)
a('<rect x="420" y="90" width="360" height="566" fill="url(#steel)"/><rect x="598" y="90" width="4" height="566" fill="#1b1c1f"/>')
a('<rect x="410" y="84" width="380" height="8" fill="#B59258"/>')
# ceiling light
a('<rect x="0" y="0" width="1200" height="56" fill="#0e0b09"/><rect x="100" y="20" width="1000" height="10" rx="5" fill="#fff2d6"/><rect x="100" y="30" width="1000" height="160" fill="url(#ceil)" opacity=".18"/>')
# floor
a('<rect x="0" y="662" width="1200" height="138" fill="url(#flr)"/>')
for i in range(12):
    a(f'<line x1="{i*110}" y1="662" x2="{i*110-60}" y2="800" stroke="#26201b" stroke-width="2"/>')
a('</svg>')
open(os.path.join(out, 'liftcab.svg'), 'w').write('\n'.join(s))
print('ok')
