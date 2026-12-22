from compare import *
import shutil
base=Path('/Users/kyle/Downloads/MOONLIGHT-Techno/Relay-01/Relay-01-G')
dest=Path('Relay-01-I')
fs=sorted(base.glob('0*.wav'))
assert len(fs)==6
for f in fs[:4]:shutil.copyfile(f,dest/f.name)
sr=44100;step=4725;N=256*step; rng=np.random.default_rng(1697)
S=np.zeros((8,N,2))
for i,f in enumerate(fs):S[i]=read(f)
G=S[:6].sum(0)
def bp(x,l,h,k=4):
 f=np.fft.rfftfreq(len(x),1/sr)
 return np.fft.irfft(np.fft.rfft(x)/np.sqrt((1+(l/(f+.01))**(2*k))*(1+(f/h)**(2*k))),len(x))
def norm(y):return y/np.sqrt(np.mean(y*y))
def wind(t,l,h):return norm(bp(rng.normal(size=len(t)),l,h))
def place(i,a,x,c):
 p=int(a*step)
 S[i,p:p+len(x),c]+=x
def cut(i,start,stop,v):
 a,b=round(start*step),round(stop*step)
 S[i,a:b]*=np.interp(np.arange(b-a),[0,420,b-a-440,b-a-1],[1,v,v,1])[:,None]
def save(name,x):
 assert abs(x).max()<.99
 sp.run(['ffmpeg','-v','error','-y','-f','f32le','-ac','2','-ar',str(sr),'-i','-','-c:a','pcm_s24le',dest/(name+'.wav')],input=x.astype('<f4').tobytes(),check=True)
