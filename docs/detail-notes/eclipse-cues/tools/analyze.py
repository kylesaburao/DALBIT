import csv, sys
rows = list(csv.DictReader(open(sys.argv[1])))
W = 12.0  # warm-up: my fast/slow start at the first level heard; slow's tau is 4 s
R = [{k: float(v) for k, v in r.items()} for r in rows]
R = [r for r in R if r['t'] >= W]
T = R[-1]['t'] - R[0]['t']
mins = T / 60
sw = sorted(r['swell'] for r in R)
def pct(p): return sw[min(len(sw) - 1, int(round(p / 100 * (len(sw) - 1))))]
P = {p: pct(p) for p in (5, 25, 50, 75, 95)}
print('span %.1f s (%.2f min), rows %d, track %.1f..%.1f' % (T, mins, len(R), R[0]['track_pos'], R[-1]['track_pos']))
print('swell p5 %.4f p25 %.4f p50 %.4f p75 %.4f p95 %.4f max %.4f' % (P[5], P[25], P[50], P[75], P[95], sw[-1]))
rms = sorted(r['rms'] for r in R)
print('rms p50 %.3f p95 %.3f max %.3f' % (rms[len(rms)//2], rms[int(.95*(len(rms)-1))], rms[-1]))
ratio = sorted(r['fast'] / r['slow'] for r in R if r['slow'] > 0)
print('fast/slow p50 %.3f p95 %.3f p99 %.3f max %.3f' % (ratio[len(ratio)//2], ratio[int(.95*(len(ratio)-1))], ratio[int(.99*(len(ratio)-1))], ratio[-1]))
def sim(r_, s_, H, C, dt_gate_time=True):
    until, events, on = -1e9, [], 0.0
    prev = None
    for x in R:
        t = x['t']
        dt = t - prev if prev is not None else 0
        prev = t
        if t < until: on += dt
        settled = t > until + C
        if settled and x['slow'] > 1e-4 and x['fast'] > x['slow'] * r_ and x['swell'] > s_:
            until = t + H; events.append((t, x['track_pos']))
    return events, on / T
ev, f = sim(1.2, -1, 2, 6)
print('(b) DROP_RATIO 1.2 (DropTime 2, cooldown 6): %d drops, %.2f/min, on %.3f, at track %s' % (len(ev), len(ev) / mins, f, ', '.join('%.1f' % e[1] for e in ev)))
if 'strobe' in rows[0]:
    st = []; was = 0
    for x in R:
        if x['strobe'] and not was: st.append(x['track_pos'])
        was = x['strobe']
    # group into drops (flashes within 2.5 s)
    g = []
    for p in st:
        if not g or abs(p - g[-1][-1]) > 2.5: g.append([p])
        else: g[-1].append(p)
    print('    ClubRig observed drops (strobe bursts): %d at track %s' % (len(g), ', '.join('%.1f' % x[0] for x in g)))
    on = sum(1 for x in R if x['beams']) / len(R)
    print('    beams enabled fraction %.3f' % on)
print('(c) rule: fast > slow*r while swell > s, hold 2.5, cooldown 4')
print('   r     s(name)      ev  ev/min  on-frac')
for r_ in (1.05, 1.1, 1.15):
    for nm in (50, 75):
        ev, f = sim(r_, P[nm], 2.5, 4)
        print('  %.2f  p%d=%.4f  %3d  %5.2f   %.3f' % (r_, nm, P[nm], len(ev), len(ev) / mins, f))
