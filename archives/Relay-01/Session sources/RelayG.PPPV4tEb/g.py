import numpy as np, subprocess as sp
from pathlib import Path
rng=np.random.default_rng(4298)
sr=44100; beat=18900; step=4725; N=step*256; pi=np.pi
S=np.zeros((6,N,2))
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
# Dark pressure moving in the gaps. Recirculate the actual kick through a narrow room.
r=room(S[0,:,0],.16,32,210,.03)
pulse=(U%4)/4
duck=np.interp(pulse,[0,.09,.27,.5,.87,1],[.04,.04,.53,.96,.94,.04])
sub=np.sin(2*pi*round(43.65*N/sr)*T*sr/N+.3*np.sin(2*pi*B))
bass=duck*sat(.9*sub+.72*norm(filt(r,38,125)),1.45)
for j in range(16):
 for a in [2,3,6,9,10,14,15]:
  if a==3 and j%3==0 or a==15 and j%2:continue
  t=tsec(.23);p=ph(t,[87.31,65.41,103.83,87.31][(a+j%3)%4],43,.019)
  x=sat(np.sin(p+.8*np.sin(2.01*p))+.43*np.sin(p*1.49),2.1)*env(t,.076,.002)
  add(1,j*16+a,x*(.67 if a%2 else 1.1),0,rng.uniform(-3,9))
mono(1,filt(bass,32,250)+.78*filt(sat(2.2*S[1,:,0]+bass),86,1200))
S[1]*=ride((0,1),(3.69,.94),(3.76,.07),(3.97,.05),(4,1),(8.38,1),(8.91,.14),(9,0),(11.98,0),(12,1),(15.5,1),(15.78,.1),(15.95,0),(16,1))[:,None]
# Build a break from skins and clap flams; bounce it dirty at a different pitch for a second layer.
for j in range(16):
 for a in [0,3,4,6,7,9,10,12,14,15]:
  if (a==10 and j%2) or (a==0 and j%4):continue
  t=tsec(.32);v=rng.uniform(.82,1.12);m=9*np.sin(j*.45)+rng.uniform(-3,4)
  if a in (4,12):
   y=noise(t,800,8600);y=sum(np.roll(y,h)*env(np.maximum(t-h/sr,0),d) for h,d in [(0,.006),(298,.007),(562,.041)])
   x=sat(y*1.7+.69*np.sin(ph(t,189,100,.01))*env(t,.047))*ramp(t,.0006,.04)
   add(2,j*16+a,x*v*(.644 if j in (9,10,11) else .80),(-.07 if a==4 else .14),m-5)
  else:
   f={0:145,3:136,6:275,7:176,9:254,10:154,14:125,15:194}[a]*rng.uniform(.96,1.045)
   p=ph(t,f,155,.009)
   x=sat(1.75*(np.sin(p)+.58*np.sin(1.57*p)+.36*np.sin(3.19*p))*env(t,.042)+.52*noise(t,250,3200)*env(t,.033))
   add(2,j*16+a,x*v*(1.07 if a in [3,10,14] else .53),rng.uniform(-.31,.27),m+(10 if a%2 else 0))
for c in range(2):
 y=S[2,:,c]
 doubled=bend(slap(y,2.927+c*.049),6,4)
 S[2,:,c]=filt(sat(y*1.7+.53*filt(doubled,340,3200)+.21*room(y,.076,420,6400,.009)),110,7600)
# New pocket on the return
S[2]*=ride((0,1),(7.9,1),(9.25,1.21),(11.66,1),(11.85,0),(15.92,0),(16,1))[:,None]
for j in range(12,16):
 for a in [2,3,7,9,11,14]:
  if a==9 and j%2:continue
  t=tsec(.24);p=ph(t,[132,174,117,233,165,144][[2,3,7,9,11,14].index(a)],57,.019)
  y=np.sin(p+.43*np.sin(1.62*p))+.37*np.sin(2.9*p)+.21*noise(t,800,3900)
  add(2,j*16+a,1.3*sat(y*2)*env(t,.074 if a in [2,7,14] else .035),.19*np.sin(a),8 if a%2 else -1)
# Chattering metal, loose swipes and splashes
for a in range(256):
 if a%4==0 and a%16!=12:continue
 t=tsec(.33)
 v=[.44,.38,.91,.46][a%4]*rng.uniform(.74,1.27)
 d=(.052+.03*np.sin(.16*a)) if a%4==2 else .022
 if a%16==12:d=.102
 if a>=192:
  if a%4 in (0,1):continue
  d=.036 if a%4==2 else .017
 p=ph(t,rng.uniform(3160,3490),-1000,.013)
 x=noise(t,3700,12600)*.7+np.sin(p+4*np.sin(p*.729))*.52
 x=filt(sat(x,1.5),2450 if a%4==2 else 4550,14100)
 add(3,a,x*v*env(t,d,.001 if a%2==0 else .007),rng.uniform(-.61,.61),rng.uniform(-5,3)+(11 if a%2 else 0))
for a in [0,64,123,144,192,224]:
 t=tsec(.91);y=noise(t,3500,14100)
 add(3,a,.58*sat(y*1.4)*env(t,.19,.002),.24,-2)
S[3]*=ride((0,1),(3.7,1),(3.79,.12),(4,1),(8.65,1.2),(9,.22),(10.8,.17),(11.7,.87),(11.84,.01),(11.99,0),(12,.95),(13.8,.65),(14.1,1.1),(16,1))[:,None]
# Synthetic torn vowel from detuned saws and a shaped friction layer
t=tsec(.68)
p=np.cumsum(108*(1+.051*np.sin(25*t)+.38*np.exp(-t/.029)-.16*np.minimum(1,t/.29)))/sr
saw=sum((2*((p*ratio)%1)-1)*v for ratio,v in [(1,1),(1.011,.69),(1.498,.5),(2.006,.43)])
source=sat(saw*2+.31*noise(t,150,6800))
oh=filt(source,430,810,5)+.76*filt(source,960,1220,5)+.33*filt(source,2400,3500,5)
ah=filt(source,660,980,6)+.91*filt(source,1410,1880,6)+.35*filt(source,2800,3350,6)
vowel=sat((oh*np.exp(-t/.098)+ah*(1-np.exp(-t/.098)))*2.9+.23*source)*env(t,.23,.001)
for b in range(8):
 for a in ([[3,6,11],[1,4,14],[6,11],[1,4],[3,6,11,14],[1,4,10],[3,6,11],[1,4,7,10,13]][b]):
  length=rng.uniform(.06,.14) if a not in [11,14] else .25
  if b==3 and a==4:length=.35
  y=rep(vowel,[.99,1.008,.93,1.06,.87][a%5]+.012*b,rng.integers(0,600))[:round(length*sr)]
  if a in [4,6]:
   # Roll the tone off across the reply and vary the release
   tt=np.arange(len(y))/sr
   blend=np.clip(.16+tt*[14,22,8,5,20,12,20,8][b],0,1)
   y=(y*(1-blend)+filt(y,200,[1450,2050,2650,1020,1870,1300,1500,2480][b])*blend)*np.exp(-tt*[4,11,8,2,14,6,12,9][b])
   if b==3:y=rep(y,.81)
  add(4,16*b+a,y*ramp(np.arange(len(y))/sr,.001,.028)*(.73 if a in [4,6] else 1)*(.81+.18*np.sin(1.64*b+.3*a)),.09*np.cos(b),rng.uniform(-6,9))
# Catch the last consonant, shorten it on the mixer and pitch the repeats against the break
for m in range(64):
 a=128+m
 if m<14 and m%3:continue
 if 14<=m<34 and m%2:continue
 if m>=62:continue
 rate=np.interp(m,[0,13,28,38,47,59,62],[.9,.99,1.05,.96,1.32,1.68,1.45])
 y=rep(vowel,rate,int(800+680*np.sin(m*.46)))[:int(sr*(.143 if m<30 else .072))]
 add(4,a,y*ramp(np.arange(len(y))/sr,.002,.014)*(.57 if m%2 else .94),.25*np.sin(m*.55),5*np.sin(m*.75))
# Scratched replies after the cut, using the end of the same sound
for a in [198,199,207,214,219,230,231,239,245,246]:
 y=rep(vowel,.67 if a%2 else .82,5180)[:3410]
 add(4,a,y*ramp(np.arange(len(y))/sr,.002,.03)*.81,.14,-3)
for i,db in enumerate([-12,-15.2,-17.4,-22,-19]):gain(i,db)
cut=ride((0,1),(7.4,1),(9.2,.36),(10.95,.21),(11.66,.71),(11.84,0),(11.99,0),(12,1),(16,1))
throw=ride((0,.21),(2.8,.22),(3.5,.83),(4.15,.21),(7,.28),(8.8,.43),(10.6,.83),(11.7,1.05),(11.92,.68),(12,.02),(13.65,.09),(15.6,.19),(16,.21))
for c in range(2):
 y=S[4,:,c]
 z=filt(y,235,7200)
 S[4,:,c]=z*cut+filt(z,1150,5700)*(1-cut)
 x=S[4,:,1-c]+.46*S[2,:,c]
 ret=np.zeros(N)
 for m in range(1,6):ret+=bend(slap(x,m*(3 if c==0 else 3.017)),3+m,4)*(.6**(m-1))
 r=room(S[2,:,c]+.83*z+.71*S[3,:,c],.139,270,7800,.014)
 w=room(S[0,:,c]+S[2,:,c],.33,370,3300,.026)
 S[5,:,c]=filt(.45*sat(ret*2.1)*throw+(.29+.31*throw)*r+.13*w,220,8200)*(.48+.52*duck)
S[5]*=ride((0,1),(11.88,1),(12,.035),(12.94,.18),(15.98,1))[:,None]
# Darken the last turn, leave just the shadow of the roll after impact
dark=ride((0,0),(11.15,0),(11.68,.73),(11.93,.82),(12,0),(16,0))
for c in range(2):
 for i in (4,5):
  y=S[i,:,c]
  S[i,:,c]=y*(1-dark)+filt(y,180,2400)*dark*.86
 shadow=slap(filt(S[4,:,c],390,2020),24)
 S[5,:,c]+=shadow*ride((0,0),(11.998,0),(12.06,.36),(12.63,.25),(13.36,.15),(13.94,0),(16,0))*(.5+.5*duck)
# All parts pass through the same nonlinear gain curve. Split the output back to stems.
bus=S.sum(0)
S*=np.tanh(bus*1.33)[None,:,:]/(bus[None,:,:]+1e-13)
S*=10**(-8.3/20)*.59/abs(S.sum(0)).max()
for i,name in enumerate(['01-Drive','02-Pressure','03-Break','04-Swipes','05-Call','06-Throw','Relay-G-Preview']):
 x=S[i] if i<6 else S.sum(0)
 print(name,20*np.log10(abs(x).max()),10*np.log10(np.mean(x*x)))
 sp.run(['ffmpeg','-v','error','-y','-f','f32le','-ac','2','-ar',str(sr),'-i','-','-c:a','pcm_s24le','Relay-01-G/'+name+'.wav'],input=x.astype('<f4').tobytes(),check=True)
