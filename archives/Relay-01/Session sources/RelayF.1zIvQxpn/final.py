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
t=tsec(.49)
p=ph(t,46,122,.020)+2*pi*640*.0019*(1-np.exp(-t/.0019))
kick=sat((np.sin(p)+.15*np.sin(2*p-.5))*env(t,.103,.00025)*2.8+.22*noise(t,1500,6100)*env(t,.005,.0002)+.52*np.sin(ph(t,149,210,.007))*env(t,.018))
kick=filt(kick,29,13000)*np.minimum(1,t/.0005)*np.clip((.48-t)/.065,0,1)
for b in range(64):
 if b==47:continue
 add(0,4*b,kick*(1 if b%4==0 else .966))
# Sub rebounds and distorted mid-bass moving around a continuous low fundamental
t=np.arange(N)/sr; phase=(np.arange(N)%beat)/beat
duck=np.clip((phase-.045)/.39,0,1)**1.8*np.minimum(1,(1-phase)*11)
grit=noise(t,44,103)
ground=np.sin(2*pi*round(43.65*N/sr)*sr/N*t+.28*np.sin(2*pi*16*sr/N*t))
bed=sat(.8*ground+.48*grit,1.9)
for a in [0,1]:S[1,:,a]=(.19*bed+.08*filt(sat(grit,2),105,390))*duck
for bar in range(16):
 q=bar*16
 for j in range(4):
  for u in [2,3]:
   if bar==11 and j==3 or (u==3 and (j+bar)%3==0):continue
   f=43.654 if u==2 else [43.65,65.406,51.913,43.654][(bar+j)%4]
   v=(1 if u==2 else .48)*[1,.83,1.04,.89][j]
   t=tsec(.18);p=ph(t,f,23,.013)
   x=sat(np.sin(p)+.37*np.sin(2*p+.65)+.19*np.sin(3*p+.1),1.95)
   add(1,q+4*j+u,.43*v*x*env(t,.077 if u==2 else .048,.005),0,-5 if u==2 else 6)
S[1]*=(.06+.94*duck[:,None]**.45)
# A shared struck metal source, also used as shavings on the hats
t=tsec(.62)
metal=sum(np.sin(2*pi*freq*t+rng.random()*pi)*env(t,.046+.14*rng.random(),.0003) for freq in [807,1246,1671,1917,2413,2677,3148,3913,4579,5491,5979,6987,8514,10560])/4
metal+=.68*noise(t,4200,13700)*env(t,.102)
metal=sat(metal,2.7)
for bar in range(16):
 q=16*bar; lift=np.sin(bar*pi/8)**2
 for j in range(16):
  if bar==11 and j>=12 or bar==15 and j>=14:continue
  v=[.15,.36,.92,.42,.11,.32,.74,.29,.16,.44,1,.37,.20,.46,.78,.30][j]
  if j%4==0 and bar%2:continue
  off=j%4==2
  d=(.043+.027*lift if off else .022)*rng.uniform(.7,1.23)
  if off:d*=[.86,1.24,.77,1.12][(bar+j//4)%4]
  if j==14 and bar in (3,7,12,14):d=.104
  t=tsec(.29); a=rng.integers(60,2200)
  x=metal[a:a+len(t)]+.33*noise(t,5100,14500)
  x=filt(x,3700 if off else 5200,12800)*env(t,d,.0015 if off else .005)
  add(3,q+j,x*v*rng.uniform(.73,1.1),.33*np.sin(.91*(q+j)),rng.normal(8 if j%2 else -1,1.7))
  if off:
   add(3,q+j,.29*noise(t,6100,12500)*env(t,d*1.4,.007),-.55*np.cos(j+bar),12)
 # muted skin and resonant hollow responses
 for j,f,v in [(1,208,.34),(3,148,.6),(6,234,.32),(7,175,.38),(10,130,.58),(13,155,.82),(15,104,.74)]:
  if (j==6 and bar%3) or (j==15 and bar%2) or (bar==11 and j>=12):continue
  if j in (3,10) and bar%4==3:j+=1
  t=tsec(.25);p=ph(t,f*rng.uniform(.96,1.03),105,.012)
  y=(np.sin(p)+.52*np.sin(1.52*p+.5)+.27*np.sin(3.05*p))*env(t,.045)
  y+=.33*noise(t,650,3900)*env(t,.011)+.28*metal[:len(t)]*env(t,.027)
  add(2,q+j,sat(y,2)*v,(-.19 if j%2 else .21),rng.uniform(2,10))
 for j in [4,12]:
  if bar==11 and j==12:continue
  t=tsec(.21);x=noise(t,920,6400)
  y=sum(np.roll(x,h)*env(np.maximum(t-h/sr,0),d) for h,d in [(0,.005),(322,.004),(590,.023)])
  add(2,q+j,filt(sat(y,1.3),600,4700)*(.24 if j==4 else .33),.12,-3)
# Damped FM metal chord, with a continuously changing pitch envelope and noisy attack
for bar in range(16):
 q=bar*16
 hits=([(7,.51,.043),(13,.32,.061)] if bar%2==0 else [(1,1,.092),(4,.83,.057)])
 if bar in [2,10]:hits=hits[:1]
 if bar in [3,15]:hits=hits[:1]+[(10,.44,.046)]
 if bar in [6,7]:hits=[]
 if bar==11:hits=[(1,.88,.168)]
 for j,v,d in hits:
  t=tsec(.62); bright=.5+.5*np.sin(2*pi*(bar/13+j/64))
  z=0
  for f,amt in [(174.61,1),(261.63,.64),(415.3 if j!=4 else 392,.37)]:
   p=ph(t,f,f*.055,.028)+.1*np.sin(t*27)
   z+=amt*np.sin(p+(2.6+2*bright)*np.sin(p*2.012+.35)*np.exp(-t/.039)+.76*np.sin(p*3.47)*np.exp(-t/.083))
  x=sat(z+.62*metal,1.9)*env(t,d,.002)
  x=filt(x,185,1450+bright*2900)
  add(4,q+j,x*v,.09*np.sin(bar),rng.uniform(-4,3))
# Filtered reflections and offbeat throws printed separately, wrapped at 16 bars
for i,target in enumerate([-.0,-.0,-.0,-.0,-.0]):
 S[i]*=10**([ -11.7,-17.0,-21,-24.5,-22][i]/20)/np.sqrt(np.mean(S[i]**2))
def delay(x,s):return np.roll(x,round(s*sr))
for ch in range(2):
 src=S[2,:,ch]*.76+S[3,:,ch]*.73+S[4,:,ch]*.8
 t=tsec(.6);ir=noise(t,370,7600)*env(t,.105,.007);ir[:340]=0
 ir/=np.linalg.norm(ir)
 room=np.fft.irfft(np.fft.rfft(src)*np.fft.rfft(ir,N))
 send=filt(S[4,:,1-ch]+.27*S[2,:,ch],300,4100)
 wet=.41*room+.29*delay(send,(3+ch*2)*step/sr)+.12*delay(send,(6+ch*2)*step/sr)
 S[5,:,ch]=filt(wet,275,8400)*(.34+.66*duck)
# Lower and taper repeated answers, leaving diffuse returns in place
for bar in (1,5,9,13):
 a=(bar*16+4)*step
 g=np.interp(np.arange(-600,9300),[-600,-190,500,3200,5600,9299],[1,.78,.79,.52,.38,1])
 S[4,a-600:a+9300]*=g[:,None]
# Quick breath before the last four bars
a=188*step
S[:5,a:a+4*step]*=np.linspace(1,0,step*4)[:,None]**6
S*=.49/abs(S.sum(0)).max()
for i,name in enumerate(['01-Kick','02-Roll','03-Skin','04-Shavings','05-Strike','06-Space','Relay-F-Preview']):
 x=S[i] if i<6 else S.sum(0)
 print(name,20*np.log10(abs(x).max()),10*np.log10(np.mean(x*x)))
 sp.run(['ffmpeg','-v','error','-y','-f','f32le','-ac','2','-ar',str(sr),'-i','-','-c:a','pcm_s24le','Relay-01-F/'+name+'.wav'],input=x.astype('<f4').tobytes(),check=True)
