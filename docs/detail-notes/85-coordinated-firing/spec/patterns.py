"""The six patterns as data: state(venue, tick, red) -> what every fixture does. A tick is a thirty-second note
(two per sixteenth step) so a flash that lasts half a step can be drawn; nothing starts off the sixteenth grid.
red = the REDUCE MOTION version."""
from rig import *
def new(): return dict(L={},H={},S={},P={},E={})
def clamp(x,a=0.0,b=1.0): return max(a,min(b,x))
def fade(t,t0,ticks=32): return clamp((t-t0)/ticks)          # REDUCE MOTION fades: 32 ticks = 4 beats
EL=ECL_V['L']; EH=ECL_V['H']; SL=STA_V['L']; SH=STA_V['H']
def lid(n): return ECL_V['Li'][n]
def put(st,i,beams): st['L'].setdefault(i,[]).extend(beams)
# ---------- ECLIPSE laser figures ----------
def e_fan(angles_by_laser,col,lvl,z1=14.0,pick=None):
    """beams from the DJ end; angles are plan degrees (180 = straight down the room, west)"""
    out={}; j=0
    for name,angs in angles_by_laser:
        for a in angs:
            if pick is None or pick(j): out.setdefault(lid(name),[]).append(e_ray(EL[lid(name)],a,z1)+(col,lvl))
            j+=1
    return out
def spread(a0,a1,n): return [a0+(a1-a0)*k/(n-1) for k in range(n)]
_b16=spread(180+46,180-46,16)
FAN24=[('Booth1',_b16[0:4]),('Booth2',_b16[4:8]),('Booth3',_b16[8:12]),('Booth4',_b16[12:16]),('Stacks2',[232,240,248,256]),('Stacks1',[128,120,112,104])]
_b12=spread(180+40,180-40,12)
FAN16=[('Booth1',_b12[0:3]),('Booth2',_b12[3:6]),('Booth3',_b12[6:9]),('Booth4',_b12[9:12]),('Stacks2',[236,250]),('Stacks1',[124,110])]
_b20=spread(180+55,180-55,20)
SHEET20=[('Booth1',_b20[0:5]),('Booth2',_b20[5:10]),('Booth3',_b20[10:15]),('Booth4',_b20[15:20])]
GATE={1:(('Walls4','Walls6'),(185,170)),2:(('Walls3','Walls5'),(165,170)),3:(('Walls1','Walls2'),(160,170))}
def e_gate(r,col,lvl,n=3,sp=4.0):
    out={}; names,(px,py)=GATE[r]
    for nm in names:
        l=EL[lid(nm)]; a=math.degrees(math.atan2(py-l['y'],px-l['x']))
        offs=[0] if n==1 else spread(-sp,sp,n)
        out[lid(nm)]=[e_ray(l,a+o,14.0)+(col,lvl) for o in offs]
    return out
def e_rung(r,col,lvl):
    """the side lasers' answer in BURST: rows 1 and 2 fire straight across the room at their partner, row 3 crosses by the back wall"""
    if r==3: return e_gate(3,col,lvl,n=2,sp=3.0)
    out={}
    for nm in GATE[r][0]:
        l=EL[lid(nm)]; out[lid(nm)]=[e_ray(l,l['facing'],z)+(col,lvl) for z in (12.6,15.4)]
    return out
FENCE={ # side -> beams (laser, far end): the far end is a wall point or the next laser's own mount
 'FR':[('Stacks1',(230.0,238.5,13.4)),('Stacks2',(230.0,80.5,13.4))],
 'NE':[('Walls4',(238.0,200.0,12.6)),('Walls4',(238.0,200.0,15.4))],
 'NW':[('Walls3',(146.5,195.0,13.0)),('Walls2',(185.0,236.5,13.0))],
 'SW':[('Walls1',(185.0,82.5,13.0)),('Walls5',(146.5,145.0,13.0))],
 'SE':[('Walls6',(238.0,140.0,12.6)),('Walls6',(238.0,140.0,15.4))]}
def e_fence(side,col,lvl):
    out={}
    for nm,end in FENCE[side]: out.setdefault(lid(nm),[]).append(end+(col,lvl))
    return out
DJ_M=(212.0,170.0)
def e_iris(R,col,lvl):
    out={}
    for i,l in enumerate(EL):
        dx,dy=DJ_M[0]-l['x'],DJ_M[1]-l['y']; n=math.hypot(dx,dy); r=min(R,0.85*n)
        px,py=DJ_M[0]-dy/n*r,DJ_M[1]+dx/n*r
        out[i]=[e_thru(l,px,py,13.5)+(col,lvl)]
    return out
def merge(st,d):
    for i,b in d.items(): put(st,i,b)
def L_cols(h): return (h['x'],h['y'])                                  # COLUMNS: straight down
def L_crown(h): return (195+0.7*(h['x']-195),170+0.7*(h['y']-170))      # CROWN: three tenths of the way in toward the floor centre
def L_spread(h): return (195+1.3*(h['x']-195),170+1.3*(h['y']-170))     # SPREAD: three tenths further out from the floor centre
MEET=(212.0,170.0)                                                      # the floor in front of the DJ: where RISER closes everything
def e_cols(st,f,look=L_cols):
    for i,h in enumerate(EH):
        r=f(h)
        if r: st['H'][i]=look(h)+r
def mix2(a,b,g): return (a[0]+(b[0]-a[0])*g,a[1]+(b[1]-a[1])*g)
def sweep(lookA,lookB,t,period,win=8):
    """looks alternate A, B every `period` ticks; over the last `win` ticks (one beat) of each period every head sweeps,
    lit and together, to the next look, arriving on the bar line"""
    ph=t%(2*period); q=ph%period; A,B=(lookA,lookB) if ph<period else (lookB,lookA)
    g=(q-(period-win)+1)/win if q>=period-win else 0.0
    return lambda h: mix2(A(h),B(h),g)
def e_all(st,key,val):
    n={'S':6,'P':4}[key]
    for i in range(n): st[key][i]=val
def e_led(st,val,keys=None):
    for k in (keys or ECL_V['E']): st['E'][k]=val
# ---------- stadium figures ----------
def by(grp): return [i for i,l in enumerate(SL) if l['grp']==grp]
def hoop(grp,sel,col,lvl):
    """each laser of the ring fires at the next laser of the same ring (by rising bearing) and ends on its mount"""
    ids=sorted(by(grp),key=lambda i:SL[i]['b']); out={}
    for k,i in enumerate(ids):
        if sel is None or sel(SL[i]):
            n=SL[ids[(k+1)%len(ids)]]; out[i]=[(n['x'],n['y'],n['z'],col,lvl)]
    return out
def deckfan(sel,col,lvl,n=2):
    out={}
    for i in by('deck'):
        l=SL[i]
        if sel is None or sel(l):
            offs=[-10,10] if n==2 else [-14,0,14]
            out[i]=[(l['x']+110*math.cos(math.radians(l['b']+o)),l['y']+110*math.sin(math.radians(l['b']+o)),l['z']+110*math.tan(math.radians(40)),col,lvl) for o in offs]
    return out
def s_iris(groups,R,col,lvl):
    out={}; cx,cy=SX['cx'],SX['cy']
    for g in groups:
        for i in by(g):
            l=SL[i]; dx,dy=cx-l['x'],cy-l['y']; n=math.hypot(dx,dy); px,py=cx-dy/n*R,cy+dx/n*R
            out[i]=[s_thru(l,px,py,SX['meetZ'])+(col,lvl)]
    return out
def s_blades(col,lvlf):
    """the tent: each outer-ring laser (r 145, 99 up) throws two beams 12 degrees below level, turned 25 and 45 degrees to one side of the line to the stage"""
    out={}
    for i in by('down'):
        l=SL[i]; out[i]=[]
        for pan in (25,45):
            a=math.radians(l['b']+180+pan); px,py=l['x']+50*math.cos(a),l['y']+50*math.sin(a)
            out[i].append(s_thru(l,px,py,l['z']-50*math.tan(math.radians(12)))+(col,lvlf(l)))
    return out
RINGS={'h89':70,'h115':105,'h139':140,'hpyl':190}
def look_rings(h,f=0.0):
    r=RINGS[h['grp']]*(1-f)+30*f; return pol(r,h['b']+(6*h['k'] if h['grp']=='hpyl' else 0))
def look_onering(h):
    if h['grp']=='hpyl': return pol(190,h['b']+6*h['k'])
    return pol(120,h['b']+{'h89':-7.5,'h115':0,'h139':7.5}[h['grp']])
def look_wide(h):                                   # TIGHT RING: the one ring drawn in to r 100
    if h['grp']=='hpyl': return pol(190,h['b']+6*h['k'])
    return pol(100,h['b']+{'h89':-7.5,'h115':0,'h139':7.5}[h['grp']])
def look_spiral(h):
    if h['grp']=='hpyl': return pol(190,h['b']+6*h['k'])
    return pol(RINGS[h['grp']],h['b']+{'h89':0,'h115':4,'h139':8}[h['grp']])
def s_heads(st,look,f):
    for i,h in enumerate(SH):
        r=f(h)
        if r: st['H'][i]=look(h)+r
def s_fam(st,key,f):
    for i,x in enumerate(STA_V[key]):
        r=f(x)
        if r is not None: st[key][i]=r
def s_led(st,val,keys=None):
    for k in (keys or STA_V['E']): st['E'][k]=val
HK={'h89':3,'h115':4,'h139':5,'hpyl':6}      # ring rank K by radius: K0 deck .. K7 rim
LK={'deck':0,'rout':1,'down':5,'pyl66':6,'pyl72':6,'rim':7}
EK={'s53':1,'s68':2,'s98':3,'s122':4,'s146':5}
# =====================================================================================
# 1 RUNWAY (intro; reversed for the outro) : 8 bars
def runway(v,t,red):
    st=new(); bar=t//32
    on=lambda b0: (0.7*fade(t,b0*32) if red else (0.7 if bar>=b0 else 0))
    if v=='eclipse':
        e_cols(st,lambda h:('h',on(h['row'])) if on(h['row'])>0 else None)
        pairs=[(4,[('Booth3',[176]),('Booth2',[184])]),(5,[('Booth4',[162]),('Booth1',[198])]),(6,[('Stacks2',[236]),('Stacks1',[124])]),
               (7,[('Booth3',[171]),('Booth2',[189]),('Booth4',[155]),('Booth1',[205]),('Stacks2',[246]),('Stacks1',[114])])]
        for b0,spec in pairs:
            if on(b0)>0: merge(st,e_fan(spec,'h',on(b0)))
        for i,p in enumerate(ECL_V['P']):
            b0=0 if p['front'] else 4
            lv=0.6*clamp((t-b0*32)/128.0) if red else 0.15*clamp(bar-b0+1,0,4)
            if lv>0: st['P'][i]=('h',lv)
        for k,b0 in (('dj',0),('haloE',0),('haloN',1),('haloS',1),('inner',2),('haloW',3),('wall',4),('corona',7)):
            if on(b0)>0: st['E'][k]=('h',on(b0)*0.7)
    else:
        s_heads(st,look_rings,lambda h:('h',on(HK[h['grp']]-3)) if on(HK[h['grp']]-3)>0 else None)
        for i in by('deck'):
            b0=4+{144:0,216:0,108:1,252:1,72:2,288:2,36:3,324:3}[round(SL[i]['b'])]
            if on(b0)>0: merge(st,deckfan(lambda l,i=i:l is SL[i],'h',on(b0),n=3))
        def wash(x):
            b0=0 if x['blk'] in FRONT_BLOCKS else 4
            lv=0.6*clamp((t-b0*32)/128.0) if red else 0.15*clamp(bar-b0+1,0,4)
            return ('h',lv) if lv>0 else None
        s_fam(st,'P',wash)
        for k,b0 in (('s53',0),('s68',0),('s98',1),('s122',2),('s146',3)):
            if on(b0)>0: st['E'][k]=('h',on(b0)*0.7)
    return st
def outro(v,t,red):
    """RUNWAY played backwards, bar for bar: bar 1 of the outro is RUNWAY's bar 8"""
    return runway(v,(7-t//32)*32+(31 if red else 0),False) if not red else runway(v,max(0,255-t),False)
# =====================================================================================
# 2 CAROUSEL (main, heads lead) : 2 bars
E_ST=['E','NE','N','NW','W','SW','S','SE']
def pointer(k,var,rev):
    """the lit stations at step k (0..7) and the ones just left. Variants: 0 ROUND one pointer, a full turn; 1 MIRROR two
    pointers leave station 1 together, one each way, meet at the back and return; 2 OPPOSITES two pointers half a turn apart"""
    def at(j):
        j%=8
        if var==1: p=j if j<=4 else 8-j; return {p,(8-p)%8}
        if rev: j=(8-j)%8
        return {j,(j+4)%8} if var==2 else {j}
    return at(k),at(k-1)
def carousel(v,t,red,rev=False,var=0):
    st=new(); s=t//2
    if v=='eclipse':
        if red:
            for side in FENCE: merge(st,e_fence(side,'h',0.5))
            e_cols(st,lambda h:('h',0.5)); e_all(st,'P',('h',0.4)); e_led(st,('h',0.4)); return st
        hot,tail=pointer((s//2)%8,var,rev)
        def lv(station): return ('a',1.0) if station in hot else (('a',0.6) if station in tail else ('h',0.3))
        e_cols(st,lambda h:lv(E_ST.index(h['q'])),look=sweep(L_cols,L_crown,t,32))      # COLUMNS one bar, CROWN the next; the crown closes or opens, lit, over beat 4
        for side,station in (('NE',1),('NW',3),('SW',5),('SE',7),('FR',0)):
            c,l=lv(station); merge(st,e_fence(side,c,l if c=='a' else 0.35))
        for i,p in enumerate(ECL_V['P']):                           # north pars with quarter N, south pars with quarter S
            st['P'][i]=lv(2 if p['deg']<180 else 6)
        for q,station in (('haloE',0),('haloN',2),('haloW',4),('haloS',6)): st['E'][q]=lv(station)
        st['E']['inner']=('h',0.3); st['E']['corona']=('h',0.3); st['E']['wall']=('h',0.4); st['E']['dj']=('h',0.5)
    else:
        base=('rim','pyl66','down')
        if red:
            for g in base: merge(st,hoop(g,None,'h',0.5))
            s_heads(st,look_onering,lambda h:('h',0.5)); s_fam(st,'P',lambda x:('h',0.4)); s_led(st,('h',0.4)); return st
        hot,tail=pointer((s//4)%8,var,rev); lhot,ltail=pointer(((s-2)//4)%8,var,rev) if s>=2 else (set(),set())
        def hv(b): return ('a',1.0) if b in hot else (('a',0.6) if b in tail else ('h',0.3))
        s_heads(st,sweep(look_onering,look_wide,t,64),lambda h:hv(h['blk']))             # ONE RING one lap, TIGHT RING the next; the ring draws in or out, lit, over the lap's last beat
        for g in base:
            merge(st,hoop(g,lambda l:l['blk'] in lhot,'a',1.0)); merge(st,hoop(g,lambda l:l['blk'] in ltail and l['blk'] not in lhot,'a',0.6))
            merge(st,hoop(g,lambda l:l['blk'] not in lhot and l['blk'] not in ltail,'h',0.35))
        s_fam(st,'P',lambda x:hv(x['blk'])); s_led(st,('h',0.3))    # each block's washes fire with its heads
    return st
# =====================================================================================
# 3 KICK WAVE (main, lasers lead) : 2 bars
def kickwave(v,t,red,var=0):
    """Variants: 0 OUT every wave runs from the DJ outward; 1 BOUNCE the beat-1 wave runs out and the beat-3 wave runs back in;
    2 SIDES the beat-1 wave fires only the north half (ECLIPSE) or front half (stadium), the beat-3 wave the other half; in each
    4 bars bar 2 leaves out its beat-3 wave and bar 4 its beat-1 wave, so each half fires 3 of its 4 waves"""
    st=new(); s=t//2; half=s//8; w=s%8; col='h' if half%2==0 else 'a'; rest=(half%8 in (3,6)) if var==2 else (half%4==3)    # SIDES: bar 2 drops its beat-3 wave, bar 4 its beat-1 wave
    back=(var==1 and half%2==1); side=(None if var!=2 else half%2)
    if v=='eclipse':
        if red:
            merge(st,e_fan([(n,a[:2]) if n.startswith('Booth') else (n,a[:1]) for n,a in FAN16],'h',0.5))
            for r in (1,2,3): merge(st,e_gate(r,'h',0.5,n=2,sp=3.0))
            e_cols(st,lambda h:('h',0.5)); e_all(st,'P',('h',0.4)); e_led(st,('h',0.4)); return st
        r=3-w//2 if back else w//2
        mine=lambda y:side is None or (y>170)==(side==0)
        if not rest:
            if r==0: merge(st,e_fan(FAN16,col,1.0))
            else: merge(st,e_gate(r,col,1.0))
            st['L']={i:b for i,b in st['L'].items() if mine(EL[i]['y'])}
        e_cols(st,lambda h:('h',0.5),look=sweep(L_cols,L_spread,t,64))    # COLUMNS two bars, SPREAD two bars; the sweep fills the last beat of the laser-free half bar
        for i,p in enumerate(ECL_V['P']):
            hot=(not rest) and mine(p['y']) and ((p['front'] and r==1) or ((not p['front']) and r==2))
            st['P'][i]=(col,1.0) if hot else ('h',0.25)
        hotE={0:('dj','wall','haloE'),1:('haloN','haloS'),2:('haloN','haloS'),3:('haloW',)}[r]
        sideE={'haloN':0,'haloS':1}
        for k in ECL_V['E']: st['E'][k]=(col,1.0) if (k in hotE and not rest and (side is None or sideE.get(k,side)==side)) else ('h',0.25)
    else:
        if red:
            for g in ('rim','pyl66','rout'): merge(st,hoop(g,None,'h',0.5))
            s_heads(st,look_rings,lambda h:('h',0.5)); s_fam(st,'P',lambda x:('h',0.4)); s_led(st,('h',0.4)); return st
        r=3-w//2 if back else w//2; hot=lambda q:(not rest) and r==q            # four ranks by radius, an eighth apart, as in ECLIPSE
        mine=lambda x:side is None or (x['blk'] in FRONT_BLOCKS)==(side==0)
        LR={'deck':0,'rout':1,'down':2,'pyl66':3,'pyl72':3,'rim':3}; ER={'s53':0,'s68':1,'s98':1,'s122':2,'s146':2}
        if hot(0): merge(st,deckfan(mine,col,1.0))
        for g in ('rout','down','pyl66','pyl72','rim'):
            if hot(LR[g]): merge(st,hoop(g,mine,col,1.0))
        s_heads(st,sweep(look_rings,look_spiral,t,64),lambda h:('h',0.5))        # RINGS two bars, SPIRAL two bars; the rings twist, lit, over the last beat of the laser-free half bar
        s_fam(st,'P',lambda x:(col,1.0) if (hot(3) and mine(x)) else ('h',0.25))
        for k in STA_V['E']: st['E'][k]=(col,1.0) if hot(ER[k]) else ('h',0.25)
    return st
# =====================================================================================
# 4 RISER (build, strobes lead) : the build's last 4 bars
def riser(v,t,red):
    st=new(); s=t//2; h0=(t%2==0); bar=s//16; beat=s//4; black=(s>=60)
    lvl=[0.4,0.6,0.8,1.0][bar]; col='h' if bar<2 else 'a'
    if red:
        g=0.4+0.4*t/128.0
        if v=='eclipse':
            merge(st,e_iris(8.0,'h',g)); e_cols(st,lambda h:('h',g)); e_all(st,'P',('h',g)); e_led(st,('h',g))
        else:
            merge(st,s_iris(('pyl66','pyl72','down'),55.0,'h',g)); s_heads(st,look_rings,lambda h:('h',g)); s_fam(st,'P',lambda x:('h',g)); s_led(st,('h',g))
        return st
    if black: return st
    R=max(0.0,1-beat/12.0); f=min(1.0,t/96.0)                    # the iris steps a beat at a time; the pools glide, lit, over the first three stages
    def strobe(order,n):                      # order: the emitter's place in its group of n
        if bar==0: return lvl if (s%4==0 and h0) else 0
        if bar==1: return lvl if (s%2==0 and h0 and (s//2)%2==order%2) else 0
        if bar==2: return lvl if (h0 and s%n==order) else 0
        return lvl if h0 else 0
    if v=='eclipse':
        merge(st,e_iris(16.0*R,col,lvl))
        for i,h in enumerate(EH): st['H'][i]=(h['x']+(MEET[0]-h['x'])*f,h['y']+(MEET[1]-h['y'])*f,col,lvl)
        outer=[i for i,x in enumerate(ECL_V['S']) if x['outer']]
        for i,x in enumerate(ECL_V['S']):
            if bar==0 or bar==3: lv=strobe(0,1)
            elif bar==1: lv=strobe(0 if x['outer'] else 1,2)
            else: lv=strobe(outer.index(i),4) if x['outer'] else (lvl if (h0 and s%2==0 and (s//2)%2==(0 if x['deg']==90 else 1)) else 0)
            if lv: st['S'][i]=lv
        e_all(st,'P',('a',[0.3,0.5,0.7,1.0][bar])); e_led(st,('a',[0.3,0.5,0.7,1.0][bar]),['haloE','haloN','haloW','haloS','inner','wall'])
        st['E']['dj']=('a',1.0)
        if bar==3: st['E']['corona']=('a',1.0)
    else:
        merge(st,s_iris(('pyl66','pyl72','down'),110.0*R,col,lvl))
        s_heads(st,lambda h:look_rings(h,f if h['grp']!='hpyl' else 0.0),lambda h:(col,lvl))
        def bars(x):
            if bar==0 or bar==3: lv=strobe(0,1)
            elif bar==1: lv=strobe(x['blk']%2,2)
            else: lv=strobe(x['blk'],8)
            return lv if lv else None
        s_fam(st,'S',bars); s_fam(st,'P',lambda x:('a',[0.3,0.5,0.7,1.0][bar]))
        for k,b0 in (('s146',0),('s122',1),('s98',2),('s68',2),('s53',3)):
            if bar>=b0: st['E'][k]=('a',[0.3,0.5,0.7,1.0][bar])
    return st
# =====================================================================================
# 5 BURST (drop, the whole rig hits, then the lasers lead) : the drop's first 4 bars
def burst(v,t,red):
    st=new(); s=t//2; h0=(t%2==0); bar=s//16; sb=s%4; beat=(s//4)%4; odd=(beat%2==0)   # beats 1 and 3
    if red:
        g=0.7*fade(t,0)
        if v=='eclipse':
            merge(st,e_fan(FAN24,'h',g,pick=lambda j:j%2==0))
            for r in (1,2,3): merge(st,e_rung(r,'a',g))
            e_cols(st,lambda h:('h',g)); e_all(st,'P',('a',g)); e_led(st,('a',g))
        else:
            merge(st,deckfan(None,'h',g)); merge(st,hoop('rim',None,'h',g)); merge(st,hoop('rout',None,'a',g))
            s_heads(st,look_rings,lambda h:('h',g)); s_fam(st,'P',lambda x:('a',g)); s_led(st,('a',g))
        return st
    fly=clamp((t-4+1)/20.0)                                        # ticks 4..23: every pool flies from the meeting point to its place, arriving on beat 4
    elook=sweep(L_cols,L_spread,t,64); slook=sweep(look_rings,look_spiral,t,64)
    hit=(s<2); wave_n=4 if v=='eclipse' else 8; wave=(2<=s<2+wave_n+1); body=(s>=12)
    pcol=lambda front:('a',0.8) if bar<2 else (('h',0.8) if (front or (s-32)>=8) else ('a',0.8))
    if v=='eclipse':
        if hit:
            merge(st,e_fan(FAN24,'w',1.0)); e_cols(st,lambda h:('w',1.0),look=lambda h:MEET); e_all(st,'S',1.0); e_all(st,'P',('w',1.0)); e_led(st,('w',1.0)); return st
        r=s-2        # the burst wave: row rank r on sixteenth r after the hit
        if not body:
            e_cols(st,lambda h:('a',0.8),look=lambda h:mix2(MEET,L_cols(h),fly))
            merge(st,e_fan(FAN24,'h',1.0,pick=lambda j:j%2==0))
            for rr in (1,2,3):
                if wave and (r==rr or r==rr+1): merge(st,e_rung(rr,'a',1.0))
            ledrank={'inner':0,'haloE':1,'haloN':1,'haloS':1,'haloW':2,'corona':3}
            for k in ECL_V['E']: st['E'][k]=('a',1.0) if (wave and ledrank.get(k,-1)==r) else ('a',0.7)
        else:
            if sb<2:
                if odd: merge(st,e_fan(FAN24,'h',1.0))
                else:
                    merge(st,e_fan(FAN24,'h',1.0,pick=lambda j:j%2==0))
                    for rr in (1,2,3): merge(st,e_rung(rr,'a',1.0))
            else: merge(st,e_fan(FAN24,'h',0.6,pick=lambda j:j%2==1))
            e_cols(st,lambda h:(('h' if odd else 'a'),1.0) if (sb<2 and (h['row']%2==0)==odd) else ('h',0.4),look=elook)
            e_led(st,('a',0.7)); st['E']['wall']=('h',1.0)
            if s%16==0 and h0: e_all(st,'S',1.0)
        for i,p in enumerate(ECL_V['P']): st['P'][i]=pcol(p['front'])
    else:
        if hit:
            merge(st,deckfan(None,'w',1.0)); merge(st,hoop('rim',None,'w',1.0)); merge(st,hoop('rout',None,'w',1.0))
            s_heads(st,lambda h:look_rings(h,1.0 if h['grp']!='hpyl' else 0.0),lambda h:('w',1.0)); s_fam(st,'S',lambda x:1.0); s_fam(st,'P',lambda x:('w',1.0)); s_led(st,('w',1.0)); return st
        K=s-2
        if not body:
            s_heads(st,lambda h:look_rings(h,(1-fly) if h['grp']!='hpyl' else 0.0),lambda h:('a',0.8))
            merge(st,deckfan(None,'h',1.0))
            for g in ('rout','down','pyl66','rim'):
                if wave and (K==LK[g] or K==LK[g]+1): merge(st,hoop(g,None,'a',1.0))
            for k in STA_V['E']: st['E'][k]=('a',1.0) if (wave and K==EK[k]) else ('a',0.7)
        else:
            if sb<2:
                merge(st,deckfan(None,'h',1.0))
                if odd: merge(st,hoop('rim',None,'h',1.0)); merge(st,hoop('rout',None,'h',1.0))
                else: merge(st,hoop('pyl66',None,'a',1.0)); merge(st,hoop('down',None,'a',1.0))
            else: merge(st,deckfan(None,'h',0.6))
            s_heads(st,slook,lambda h:(('h' if odd else 'a'),1.0) if (sb<2 and (HK[h['grp']]%2==1)==odd) else ('h',0.4))
            s_led(st,('a',0.7))
            if s%16==0 and h0: s_fam(st,'S',lambda x:1.0)
        s_fam(st,'P',lambda x:pcol(x['blk'] in FRONT_BLOCKS))
    return st
# =====================================================================================
# 6 CANOPY (breakdown, lasers lead quietly; strobes sparkle) : 4 bars
# The wave is a step table: one value per step, held for the whole step, so every change falls on the sixteenth grid.
CANOPY_STEPS=32
CANOPY_W=[round(0.5+0.5*math.cos(2*math.pi*k/CANOPY_STEPS),2) for k in range(CANOPY_STEPS)]   # wave value per step: 1 at the crest, 0 in the trough
CANOPY_LAG=4                                   # steps each group reads behind the group before it
CANOPY_LEVEL=(0.25,0.95)                       # normal level at wave value 0 and 1
CANOPY_LEVEL_RED=(0.43,0.77)                   # REDUCE MOTION: half depth
CANOPY_FAR=(12.5,15.5)                         # ECLIPSE far-end height (studs) at wave value 0 and 1
CANOPY_FAR_RED=13.0                            # REDUCE MOTION: far ends held level
CANOPY_SIXTEENTHS={'eclipse':1,'hanmadang':2}  # sixteenth notes a laser step lasts: ECLIPSE 32 steps = 2 bars, stadium 32 steps = 4 bars
CANOPY_COLOUR_SIXTEENTHS=2                     # pars and washes: an eighth note a step, 32 steps = 4 bars, at both venues
CANOPY_COLOUR_LAG=8                            # the back half reads a quarter cycle behind the front half
def canopy_w(step,lag): return CANOPY_W[(step-lag)%CANOPY_STEPS]
def canopy_level(w,red):
    lo,hi=CANOPY_LEVEL_RED if red else CANOPY_LEVEL; return round(lo+(hi-lo)*w,3)
def canopy_far(w,red): return CANOPY_FAR_RED if red else round(CANOPY_FAR[0]+(CANOPY_FAR[1]-CANOPY_FAR[0])*w,2)
def canopy(v,t,red):
    st=new(); s=t//2; h0=(t%2==0); step=s//CANOPY_SIXTEENTHS[v]
    mixv=lambda back: ('m',round(1-canopy_w(s//CANOPY_COLOUR_SIXTEENTHS,CANOPY_COLOUR_LAG if back else 0),2))   # share of the second colour
    if v=='eclipse':
        j=0
        for name,angs in SHEET20:
            for a in angs:
                w=canopy_w(step,CANOPY_LAG*(j//5))          # each Booth laser's five beams are one group, a beat behind the laser to its south
                put(st,lid(name),[e_ray(EL[lid(name)],a,canopy_far(w,red))+('h',canopy_level(w,red))]); j+=1
        e_cols(st,lambda h:('h',0.25),look=L_crown)
        if not red:
            beat=s//4; outer=[i for i,x in enumerate(ECL_V['S']) if x['outer']]
            if s%4==2 and h0: st['S'][outer[beat%4]]=0.35
            if s%32==0 and h0:
                for i,x in enumerate(ECL_V['S']):
                    if not x['outer']: st['S'][i]=0.35
        for i,p in enumerate(ECL_V['P']): st['P'][i]=(('h' if red else mixv(not p['front'])),0.5)
        e_led(st,('h',0.3)); st['E']['wall']=('h',0.4)
    else:
        merge(st,s_blades('h',lambda l:canopy_level(canopy_w(step,CANOPY_LAG*l['blk']),red)))     # eight blocks, 4 steps apart: one full turn
        s_heads(st,look_onering,lambda h:('h',0.25))
        if not red:
            beat=s//4
            if s%4==2 and h0: s_fam(st,'S',lambda x:0.35 if x['blk']==beat%8 else None)
        s_fam(st,'P',lambda x:(('h' if red else mixv(x['blk'] not in FRONT_BLOCKS)),0.5))
        s_led(st,('h',0.3))
    return st
def _fr(pairs): return pairs
def cvar(var,rev=False): return lambda v,t,red: carousel(v,t,red,rev=rev,var=var)
def kvar(var): return lambda v,t,red: kickwave(v,t,red,var=var)
PATTERNS=[
 dict(key='runway',fn=runway,ticks=256,loop=False,frames=[(b*32,'bar %d'%(b+1)) for b in range(8)],looks={'eclipse':[(0,'COLUMNS')],'hanmadang':[(0,'RINGS')]}),
 dict(key='carousel',fn=carousel,ticks={'eclipse':64,'hanmadang':128},loop=True,
      frames={'eclipse':[(0,'1.1'),(4,'1.1 and'),(16,'1.3'),(20,'1.3 and'),(28,'1.4 and: the crown closing, lit'),(32,'2.1, heads at CROWN'),(44,'2.2 and'),(4,'the next CAROUSEL phrase, 1.1 and: turning the other way',cvar(0,True))],
              'hanmadang':[(4,'1.1 and'),(20,'1.3 and'),(36,'2.1 and'),(52,'2.3 and'),(60,'2.4 and: the ring drawing in, lit'),(68,'3.1 and, heads at TIGHT RING'),(100,'4.1 and'),(12,'the next CAROUSEL phrase, 1.2 and: turning the other way',cvar(0,True))]},
      looks={'eclipse':[(0,'COLUMNS'),(24,'sweep'),(32,'CROWN'),(56,'sweep')],'hanmadang':[(0,'ONE RING'),(56,'sweep'),(64,'TIGHT RING'),(120,'sweep')]},
      variants=[('ROUND','one pointer, a full turn (the version drawn in the strips)',cvar(0),{'eclipse':12,'hanmadang':20}),
                ('MIRROR','two pointers leave station 1 together, one each way round, meet at the back and return',cvar(1),{'eclipse':12,'hanmadang':20}),
                ('OPPOSITES','two pointers half a turn apart',cvar(2),{'eclipse':12,'hanmadang':20})]),
 dict(key='kickwave',fn=kickwave,ticks=128,loop=True,frames=[(0,'1.1'),(4,'1.1 and'),(8,'1.2'),(12,'1.2 and'),(60,'2.4 and: heads sweeping to %s, lit'),(80,'3.3, heads at %s'),(84,'3.3 and'),(92,'3.4 and')],
      looks={'eclipse':[(0,'COLUMNS'),(56,'sweep'),(64,'SPREAD'),(120,'sweep')],'hanmadang':[(0,'RINGS'),(56,'sweep'),(64,'SPIRAL'),(120,'sweep')]},
      variants=[('OUT','every wave runs from the DJ (stage) outward (the version drawn in the strips)',kvar(0),{'eclipse':4,'hanmadang':4}),
                ('BOUNCE','the beat-1 wave runs out and the beat-3 wave runs back in',kvar(1),{'eclipse':20,'hanmadang':20}),
                ('SIDES','the beat-1 wave fires only the north half (stadium: the front half), the beat-3 wave the other half; each half sits out one wave in 4 bars',kvar(2),{'eclipse':4,'hanmadang':4})]),
 dict(key='riser',fn=riser,ticks=128,loop=False,frames=[(0,'bar 1 beat 1, iris %s'),(32,'bar 2 beat 1, iris %s'),(40,'bar 2 beat 2, iris %s'),(64,'bar 3 beat 1, iris %s'),(72,'bar 3 beat 2, iris %s'),(96,'bar 4 beat 1, iris closed'),(112,'bar 4 beat 3'),(120,'bar 4 beat 4: dark')],
      looks={'eclipse':[(0,'gliding, lit, from COLUMNS to the floor in front of the DJ'),(96,'held in front of the DJ')],'hanmadang':[(0,'ring heads gliding, lit, from RINGS to the stage; pylon heads hold'),(96,'held on the stage')]}),
 dict(key='burst',fn=burst,ticks=128,loop=False,frames={'eclipse':[(0,'1.1 the hit'),(4,'1.1 + 2 sixteenths'),(8,'1.2: pools flying out'),(14,'1.2 + 3 sixteenths'),(24,'1.4'),(28,'1.4 and'),(32,'2.1'),(72,'3.2, heads at SPREAD')],
                                             'hanmadang':[(0,'1.1 the hit'),(6,'1.1 + 3 sixteenths'),(12,'1.2 + 2 sixteenths: pools flying out'),(18,'1.3 + 1 sixteenth'),(24,'1.4'),(28,'1.4 and'),(32,'2.1'),(72,'3.2, heads at SPIRAL')]},
      looks={'eclipse':[(0,'hit at the DJ, then flying out, lit'),(24,'COLUMNS'),(56,'sweep'),(64,'SPREAD'),(120,'sweep')],'hanmadang':[(0,'hit on the stage, then flying out, lit'),(24,'RINGS'),(56,'sweep'),(64,'SPIRAL'),(120,'sweep')]}),
 dict(key='canopy',fn=canopy,ticks=128,loop=True,frames=[(k*16+4,'%d.%d and'%(k//2+1,(k%2)*2+1)) for k in range(8)],looks={'eclipse':[(0,'CROWN')],'hanmadang':[(0,'ONE RING')]}),
]
IRIS={'eclipse':16.0,'hanmadang':110.0}
def iris_radius(v,t): return IRIS[v]*max(0.0,1-(t//8)/12.0)
