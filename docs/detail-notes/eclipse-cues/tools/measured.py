# Onset -> detection on the logged Play run, using the game's own logged fast/slow/swell (laserlog.csv)
import csv, math, statistics as st
R=[{k:float(v) for k,v in r.items()} for r in csv.DictReader(open('docs/detail-notes/5c1-tools/laser/laserlog.csv'))]
LO,HI=0.090,0.215
def onset(i_det, win=1.5):
    t0=R[i_det]['t']
    pre=[r['rms'] for r in R if t0-4<=r['t']<t0-win]
    base=st.median(pre)
    for r in R:
        if t0-win<=r['t']<=t0 and r['rms']>max(2*base,0.2):
            return t0-r['t'], base
    return None, base
du=pu=-math.inf; out=[]
for i,r in enumerate(R):
    c=r['t']; lift=min(max((r['swell']-LO)/(HI-LO),0),1)
    if c>4 and c>du+6 and r['fast']>r['slow']*1.2:
        du=c+2; out.append(('drop',i,lift))
    if c>4 and c>pu+4 and r['fast']>r['slow']*1.05 and lift>0.72:
        pu=c+2.5; out.append(('peak',i,lift))
lags={'drop':[], 'peak':[]}
for kind,i,lift in out:
    lag,base=onset(i)
    print('%s track %6.1f lift %.2f f/s %.2f  onset->detect %s (pre median %.3f)'%(kind,R[i]['track_pos'],lift,R[i]['fast']/R[i]['slow'],'none' if lag is None else '%.0f ms'%(lag*1000),base))
    if lag is not None: lags[kind].append(lag)
for k,v in lags.items():
    if v: print(k, 'n',len(v),'median %.0f ms, range %.0f..%.0f'%(st.median(v)*1000,min(v)*1000,max(v)*1000))
