import numpy as np, wave
from pathlib import Path
rng=np.random.default_rng(4773)
rate=44100
unit=rate*60/148/4
N=round(unit*32)
pi=np.pi
def band(y,l,h):
 f=np.fft.rfftfreq(len(y),1/rate)
 return np.fft.irfft(np.fft.rfft(y)/np.sqrt((1+(l/(.001+f))**8)*(1+(f/h)**8)),len(y))
def dirt(n,l,h):
 y=band(rng.standard_normal(n),l,h)
 return y/y.std()
def phase(hz):return np.cumsum(hz)*(2*pi/rate)
def save(name,x):
 x-=np.mean(x)
 x[:80]*=np.linspace(0,1,80)
 x[-240:]*=np.linspace(1,0,240)
 x*=.70/np.abs(x).max()
 q=np.rint(x*8388607).astype('<i4')
 with wave.open(str(Path('Relay-01-K')/name),'wb') as w:
  w.setparams((1,3,rate,N,'NONE','not compressed'))
  w.writeframes(q.view('u1').reshape(-1,4)[:,:3].copy().tobytes())
 print(name,len(q),20*np.log10(abs(x).max()),10*np.log10(np.mean(x*x)))
t=np.arange(N)/rate
u=np.arange(N)/unit
# A continuous, unstable driven bass voice. Leave room for the stock kick to own the downbeat.
z=dirt(N,3,17)
freq=np.interp(u,[0,3.2,3.91,6.2,7.6,8,11,11.55,12.9,15,15.86,18.3,19.4,20,22.2,23.9,26.75,28.3,30.3,31.95],[43.65,43.65,49,43.65,43.65,51.91,51.91,44,43.65,43.65,53,43.65,43,43.65,43.65,39,43.65,43.65,52,43.65])
p=phase(freq+.42*z)
a=np.interp(u%4,[0,.48,1.2,1.97,2.42,3.15,3.76,4],[.04,.09,.52,1,.89,.74,.36,.04])
y=a*(np.sin(p+.16*np.sin(p*2.023))+.40*np.sin(2*p-.34)+.14*np.sin(3*p+.4))
for i,v in [(1,.64),(3,.43),(6,.9),(7,.56),(10,.94),(13,.56),(15,.95),(18,.8),(19,.6),(21,.8),(23,.78),(26,1),(27,.57),(29,.58),(30,.82)]:
 off=round(unit*i+rng.uniform(55,254))
 q=t[:min(N-off,8100)]
 phase0=phase(87.3*(1+.62*np.exp(-q/.016))+.8*z[:len(q)])
 hit=np.sin(phase0+1.4*np.sin(1.989*phase0)*np.exp(-q/.036))
 y[off:off+len(q)]+=v*hit*np.exp(-q/.069)*(1-np.exp(-q/.003))*np.minimum(1,(q[-1]-q)/.014)
y+=.106*band(dirt(N,50,270),54,250)*a
save('K-Low-148.wav',band(np.tanh(1.84*y)+.19*band(np.tanh(4*y),140,950),31,1300))
# Inharmonic friction and pitched steel. One open answer followed by a bar of progressively tighter chops.
out=np.zeros(N)
for j,d,v,root in [(3,1.51,1,174.6),(6,.62,.66,174.6),(11,2.24,.86,130.81),(17,1.75,1,174.6),(20,.81,.78,174.6),(23,.61,.68,196),(26,1.29,.91,174.6),(29,.86,.74,130.81),(31,.66,.58,130.81)]:
 a=round(j*unit+rng.uniform(-130,140));n=round(d*unit)
 tt=t[:n]; w=dirt(n,14,105);h=np.zeros(n)
 stroke=np.sin(pi*tt/(tt[-1]+.0001))**.5
 for rat,amp in [(1,1),(1.005,.53),(1.51,.66),(2.034,.48),(3.21,.28),(4.13,.17)]:
  ph=phase(root*rat*(1+.009*w+.067*np.exp(-tt/.022)-.046*tt/tt[-1]))
  h+=amp*np.sin(ph+(1.34*stroke+.6)*np.sin(1.5*ph+.2*w)+rng.uniform(0,.85))
 x=h+.43*dirt(n,680,4900)*stroke+.17*dirt(n,3500,8700)*np.exp(-tt/.012)
 y=np.tanh(1.7*x)*(.95+.11*w)
 y=band(y,184,5200)*np.minimum(1,tt/.0014)*np.minimum(1,(tt[-1]-tt)/.013)
 out[a:a+n]+=v*y*(.45+.55*np.exp(-tt/.082))
save('K-Steel-148.wav',out)
