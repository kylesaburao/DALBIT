# Option (a) on the logged loop: replay raw RmsLevel (sample-and-hold to 60 fps) through ClubRig's drop rule
import csv, math, statistics as st, sys
sys.path.insert(0,'.')
from sim_lag import Rig, DT
R=[{k:float(v) for k,v in r.items()} for r in csv.DictReader(open('docs/detail-notes/5c1-tools/laser/laserlog.csv'))]
ts=[r['t'] for r in R]; rms=[r['rms'] for r in R]
# the 7 musical onsets, read off the log (first loud sample of the new section; +-0.13 s)
ONSETS=[25.58,89.58,121.58,157.39,173.43,189.43,221.89]
logged=[25.95,89.71,122.18,157.93,173.96,189.66,222.46]
print('logged lags (game values):',[round((d-o)*1000) for d,o in zip(logged,ONSETS)],'median',round(st.median([d-o for d,o in zip(logged,ONSETS)])*1000))
def run(rig):
    out=[]; j=0; t=ts[0]
    while t<ts[-1]:
        while j+1<len(ts) and ts[j+1]<=t: j+=1
        d,_,_=rig.step(rms[j])
        if d: out.append(t)
        t+=DT
    return out
dur=ts[-1]-ts[0]
print('fast  ratio cool | drops/min | lag per onset (ms)                     median | extra (not 0..2.5 s after an onset)')
for ft,r,cool in [(0.6,1.2,6),(0.4,1.2,6),(0.3,1.2,6),(0.3,1.3,6),(0.3,1.4,6),(0.2,1.3,6),(0.2,1.4,6),(0.2,1.5,6),(0.15,1.5,6),(0.1,1.5,6),(0.1,1.8,6)]:
    d=run(Rig(fast_tau=ft,ratio=r,cool=cool))
    lags=[]
    for o in ONSETS:
        hit=[x-o for x in d if 0<=x-o<=2.5]
        lags.append(round(hit[0]*1000) if hit else None)
    extra=[x for x in d if not any(0<=x-o<=2.5 for o in ONSETS)]
    good=[l for l in lags if l is not None]
    print(f'{ft:.2f}  {r:.1f}   {cool}  |  {len(d)/dur*60:4.1f}     | {str(lags):40s} {st.median(good) if good else "-":>5} | {len(extra)}')
