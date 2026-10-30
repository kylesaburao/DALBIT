import csv, math
R=[{k:float(v) for k,v in r.items()} for r in csv.DictReader(open('docs/detail-notes/5c1-tools/laser/laserlog.csv'))]
ts=[r['t'] for r in R]; rms=[r['rms'] for r in R]
# relative spread: rms / centred 2 s mean
rel=[]
for i,t in enumerate(ts):
    xs=[rms[j] for j in range(max(0,i-10),min(len(ts),i+10))]
    m=sum(xs)/len(xs)
    if m>0.05: rel.append(rms[i]/m)
rel.sort(); q=lambda p: rel[int(p*(len(rel)-1))]
print('rms / local 2s mean: p5 %.2f p25 %.2f p50 %.2f p75 %.2f p95 %.2f'%(q(.05),q(.25),q(.5),q(.75),q(.95)))
# logged drops (strobe rising edges, grouped)
was=0; ev=[]
for r in R:
    if r['strobe'] and not was and (not ev or r['t']-ev[-1]>2.5): ev.append(r['t'])
    was=r['strobe']
print('logged strobe starts t:', ev)
for e in ev:
    print('--- strobe at t %.2f track %.1f'%(e, [r['track_pos'] for r in R if r['t']==e][0]))
    for r in R:
        if e-3.0<=r['t']<=e+0.6:
            print('  %6.2f %6.2f rms %.3f fast %.3f slow %.3f f/s %.2f %s'%(r['t']-e,r['track_pos'],r['rms'],r['fast'],r['slow'],r['fast']/r['slow'],'S' if r['strobe'] else ''))
