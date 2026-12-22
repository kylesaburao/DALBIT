import numpy as np, subprocess as sp
from pathlib import Path
rng=np.random.default_rng(4298)
sr=44100; beat=18900; step=4725; N=step*256; pi=np.pi
S=np.zeros((8,N,2))
def tsec(s):return np.arange(round(s*sr))/sr
def filt(y,lo=0,hi=19000,pow=2):
 f=np.fft.rfftfreq(len(y),1/sr)
 return np.fft.irfft(np.fft.rfft(y)*((f/(f+1e-9)) if lo==0 else (1+(lo/(f+.001))**(2*pow))**-.5)*(1+(f/hi)**(2*pow))**-.5,len(y))
def noise(t,l,h):
 y=filt(rng.normal(size=len(t)),l,h,4);return y/y.std()
def add(k,n,x,pan=0,ms=0):
 a=(round(n*step+ms*.001*sr)+np.arange(len(x)))%N
 S[k,a,0]+=x*np.sqrt(1-pan);S[k,a,1]+=x*np.sqrt(1+pan)
def env(t,d,a=.0006):return (1-np.exp(-t/a))*np.exp(-t/d)
def sat(x,g=1):return np.tanh(x*g)
def ph(t,f,drop,tau):return 2*pi*(f*t+drop*tau*(1-np.exp(-t/tau)))
# Tight low kick, textured transient and a short overdriven shell
rng=np.random.default_rng(821)
T=tsec(N/sr); U=T*sr/step; B=U/16
def ride(*pairs):return np.interp(B,*zip(*pairs))
def rep(x,speed=1,start=0):
 return np.interp(np.arange(int((len(x)-start)/speed))*speed+start,np.arange(len(x)),x)
def ramp(t,a,d):return np.minimum(1,t/a)*np.clip((t[-1]-t)/d,0,1)
def norm(x):return x/np.sqrt(np.mean(x*x))
def slap(y,k):return np.roll(y,round(k*step))
def room(x,sec,low,high,pre):
 t=tsec(sec*5);ir=noise(t,low,high)*env(t,sec,.012)
 ir[:round(pre*sr)]=0
 return np.fft.irfft(np.fft.rfft(x)*np.fft.rfft(ir/np.linalg.norm(ir),N))
def bend(y,ms,length):
 return np.interp((np.arange(N)-sr*.001*ms*np.sin(2*pi*B*16/length))%N,np.arange(N),y)
def mono(i,y):S[i]=y[:,None]
def gain(i,db):S[i]*=10**(db/20)/np.sqrt(np.mean(S[i]**2))
# Resynthesize the downbeat with a harder wooden attack; use a driven parallel mid channel.
t=tsec(.45)
p=ph(t,46,116,.019)+2*pi*615*.0015*(1-np.exp(-t/.0015))
k=sat((np.sin(p)+.19*np.sin(2*p-.48))*env(t,.11,.0002)*2.7+.42*noise(t,900,6600)*env(t,.004,.0001)+.74*np.sin(ph(t,187,213,.005))*env(t,.019))
k=filt(k,30,11500)*ramp(t,.00025,.06)
k+=.52*filt(sat(k,4.9),135,4400,3)*np.exp(-t/.043)
for b in range(64):
 if b in [15,36,37,38,39,40,41,42,43,44,45,46,47,63]:continue
 add(0,b*4,k*[1.04,.946,.99,.97][b%4])
rng=np.random.default_rng(739)
pulse=(U%4)/4
duck=np.interp(pulse,[0,.09,.27,.5,.87,1],[.04,.04,.53,.96,.94,.04])
# Bass guitar-like legato slides with independent harmonic plucks under the kick.
for bar in range(16):
 if bar in [9,10,11]:continue
 for a,L,f,g,v in [(0,7.7,43.65,43.65,.88),(8,4.9,43.65,43.65,1),(13,2.96,65.41 if bar%2 else 51.91,43.65,.93)]:
  if a==13 and bar in [1,3,5,8,14,15]:continue
  if a==8 and bar in (2,7,13):f=51.91
  t=tsec(L*step/sr)
  pitch=g+(f-g)*np.clip(1-(t-.044)/.153,0,1)
  p=2*pi*np.cumsum(pitch+4.6*np.exp(-t/.015))/sr
  x=np.sin(p)+(.45+.28*np.exp(-t/.087))*np.sin(2*p-.25)+.21*np.sin(3*p+.31)+.13*np.sin(4*p+.6)
  x+=np.exp(-t/.086)*sum(np.sin(p*j+.04*j*j)*.12 for j in range(5,13))
  add(1,16*bar+a,v*x*ramp(t,.006,.026))
mono(1,filt(S[1,:,0],30,850)*(.06+.94*duck**.62))
S[1]*=ride((0,1),(3.56,1),(3.76,0),(4,1),(8.25,1),(8.94,0),(11.96,0),(12,1),(15.71,1),(15.86,0),(16,1))[:,None]
# Dry skin and rim. Modal frequencies and decay differ per hand position.
for j in range(16):
 pattern=([3,6,10,15],[2,7,10,13],[3,5,9,10,14],[3,6,11,14,15])[j%4]
 if j in (9,10,11):pattern=[[0,3,6,8,11,14],[1,4,6,7,10,12,15],[0,3,4,6,10,11]][j-9]
 if j in (12,13):pattern=[3,6,11,13,15] if j==12 else [2,7,10,14]
 for a in pattern:
  t=tsec(.31);low=a in (3,10,14)
  f=(139 if low else 234)*rng.uniform(.953,1.057)
  x=np.zeros(len(t))
  for ratio,amp,d in [(1,1,.077),(1.59,.63,.038),(2.13,.52,.031),(2.65,.28,.026),(4.22,.16,.012)]:
   x+=amp*np.sin(ph(t,f*ratio,54*ratio,.006)+rng.uniform(0,1))*env(t,d*(1 if low else .57),.0005)
  x+=.82*noise(t,1100,5900)*env(t,.007)
  add(2,j*16+a,x*(.89 if low else .62)*rng.uniform(.8,1.2),-.26 if low else .27,rng.uniform(4,16) if a%2 else -3)
 for a in [4,12]:
  if (j in [3,11,15] and a==12) or j in [12,13]:continue
  t=tsec(.21);x=noise(t,670,3700);z=0
  for h in [0,262,621]:
   z=z+np.roll(x,h)*env(np.maximum(0,t-h/sr),.022 if h else .005)
  add(2,16*j+a,1.05*z,.07,rng.uniform(-12,1))
for c in range(2):S[2,:,c]=filt(np.tanh(1.35*S[2,:,c]),115,7100)
# Grain shaker and alternating open and shut cymbals, more air on the left.
for a in range(256):
 if a%4==0:continue
 t=tsec(.31)
 if a%4==2:
  v=rng.uniform(.78,1.12)
  x=noise(t,4900,14900)*env(t,.046+.023*np.sin(a*.318),.0009)
  x+=.53*np.sin(2*pi*6670*t+3*np.sin(2*pi*2550*t))*env(t,.064,.0002)
  add(3,a,x*v,.2,rng.uniform(-4,1))
 else:
  x=noise(t,6700,12600)*env(t,.018,.012)
  add(3,a,x*rng.uniform(.49,1.14),-.51,9+4*np.sin(a*.4))
for c in range(2):
 S[3,:,c]+=.3*room(S[3,:,c],.059,5000,14900,.006)
S[3]*=ride((0,1),(3.67,1),(3.74,.05),(4,1),(7.9,1.13),(9,.12),(10.5,.16),(11.55,1.2),(11.84,.02),(12,.75),(13.68,.85),(14,1.08),(15.73,1),(15.88,.13),(16,1))[:,None]
# Synthetic torn vowel from detuned saws and a shaped friction layer
t=tsec(.68)
p=np.cumsum(108*(1+.051*np.sin(25*t)+.38*np.exp(-t/.029)-.16*np.minimum(1,t/.29)))/sr
saw=sum((2*((p*ratio)%1)-1)*v for ratio,v in [(1,1),(1.011,.69),(1.498,.5),(2.006,.43)])
source=sat(saw*2+.31*noise(t,150,6800))
oh=filt(source,430,810,5)+.76*filt(source,960,1220,5)+.33*filt(source,2400,3500,5)
ah=filt(source,660,980,6)+.91*filt(source,1410,1880,6)+.35*filt(source,2800,3350,6)
vowel=sat((oh*np.exp(-t/.098)+ah*(1-np.exp(-t/.098)))*2.9+.23*source)*env(t,.23,.001)
# A single close, dry interjection instead of G's doubled hook.
for a,rate,L in [(3,.91,.214),(11,1.05,.092),(23,.8,.128),(35,.92,.207),(49,1.03,.142),(67,.87,.252),(75,1.09,.1),(99,.98,.183),(115,.89,.223),(127,1.04,.094),(135,.81,.25),(227,.93,.18),(235,.99,.092),(247,.78,.21)]:
 y=rep(vowel,rate,400)[:int(L*sr)]
 add(4,a,y*ramp(np.arange(len(y))/sr,.001,.033),-.1,rng.uniform(-5,9))
for c in range(2):
 y=S[4,:,c]
 S[4,:,c]=filt(y+.14*slap(y,3.02),224,5800)
# Swelling bowed chord lives on the sides. Its noisy upper part rises ahead of its pitched body.
for a,d,notes in [(16.8,.39,[261.63,392,415.3]),(41.7,.32,[261.63,349.23,415.3]),(52.7,.68,[261.63,392,415.3]),(81,.54,[261.63,349.23,415.3]),(104.5,.39,[261.63,392,415.3]),(119.7,.73,[261.63,392,415.3]),(139,1.68,[261.63,349.23,415.3]),(161,2.91,[261.63,392,415.3]),(209,.49,[261.63,349.23,415.3]),(240.9,.47,[261.63,392,415.3])]:
 t=tsec(d);e=np.sin(pi*t/d)**.83
 for c in range(2):
  wall=0
  for f in notes:
   for k in [-1,1]:
    p=2*pi*f*t*(1+k*rng.uniform(.001,.007))+.16*np.sin(24*t)+rng.uniform(0,6)
    wall+=np.sin(p)+.47*np.sin(2*p)+.21*np.sin(3*p)+.14*np.sin(5*p)
  r=norm(wall)*e+.23*noise(t,850,4400)*np.sqrt(e)
  inds=(int(a*step)+np.arange(len(t)))%N
  S[5,inds,c]+=r*(.75 if d>1 else 1)
for c in range(2):
 y=S[5,:,c];S[5,:,c]=filt(y+.54*room(y,.31,400,4300,.026),315,3900)*(.5+.5*duck)
S[5]*=ride((0,1),(11.74,1),(11.95,0),(12.88,0),(13,1),(16,1))[:,None]
# High droplet with descending bend and a drifting tape echo
for a,f,v in [(26,1046.5,1),(30,783.99,.63),(58,698.46,.88),(78,1046.5,.68),(91,783.99,.92),(110,698.46,.71),(148,1046.5,1),(154,783.99,.66),(183,1046,.75),(202,1046,.85),(206,783.99,.56),(220,698.46,.9),(252,1046,.7)]:
 if a in [30,78,206]:continue
 t=tsec(.56);p=ph(t,f*.956,.127*f,.032)
 y=np.sin(p+1.75*np.sin(2.71*p)*np.exp(-t/.019))*env(t,.088,.002)
 add(6,a,y*v,.38,-6)
for c in range(2):
 y=S[6,:,c].copy()
 S[6,:,c]*=.708
 for j in range(1,5):
  S[6,:,c]+=bend(slap(y,3*j),2.2,4)*.53**j*(1.37 if c!=j%2 else .49)
 S[6,:,c]=filt(S[6,:,c],570,6400)
# Independent brushed snare loop squeezed into fast subdivisions; feedback follows the drummer.
for j in range(124):
 a=128+j*.5
 if j<32 and j%6 or 32<=j<72 and j%4 or 72<=j<106 and j%2:continue
 t=tsec(.16)
 y=noise(t,620+j*10,5000+j*32)*env(t,.022,.001)+.83*np.sin(ph(t,187+j,137,.01))*env(t,.04)
 add(7,a,y*rng.uniform(.68,1.05),.49*np.sin(j*.25),rng.uniform(-4,5))
for c in range(2):
 y=S[7,:,c]; S[7,:,c]=filt(y+.56*slap(y,1.49)+.51*room(y,.118,620,5900,.009),330,5800)
S[7]*=ride((0,0),(7.95,0),(8,.7),(9,.87),(11.44,1),(11.7,.66),(11.92,.07),(12.3,0),(16,0))[:,None]
for i,db in enumerate([-12,-15,-17.8,-22.5,-21.2,-23,-26,-23.6]):gain(i,db)
S[6]*=ride((0,.68),(8,.68),(10,.85),(12,.96),(14,1),(15.5,.68),(16,.68))[:,None]
S*=.58*10**(-1/20)/abs(S.sum(0)).max()
for i,name in enumerate(['01-Drive','02-Glide','03-Hand','04-Air','05-Call','06-Swell','07-Drop','08-Roll','Relay-H-Preview']):
 x=S[i] if i<8 else S.sum(0)
 print(name,20*np.log10(abs(x).max()),10*np.log10(np.mean(x*x)))
 sp.run(['ffmpeg','-v','error','-y','-f','f32le','-ac','2','-ar',str(sr),'-i','-','-c:a','pcm_s24le','Relay-01-H/'+name+'.wav'],input=x.astype('<f4').tobytes(),check=True)
