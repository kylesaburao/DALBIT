import numpy as np,subprocess as sp,glob
def load(p):
 return np.frombuffer(sp.check_output(['ffmpeg','-v','error','-i',p,'-f','f32le','-']),'<f4').reshape(-1,2)
x=load('Relay-01-G/Relay-G-Preview.wav')
st=[load(p) for p in sorted(glob.glob('Relay-01-G/0*.wav'))]
assert len(st)==6 and all(y.shape==(1209600,2) for y in st)
print('sum error',abs(sum(st)-x).max(),'seam',x[0]-x[-1],'normal step',np.percentile(abs(np.diff(x,axis=0)),99))
ms=np.stack([x.mean(axis=1),(x[:,0]-x[:,1])/2],axis=1).reshape(-1,2400,2)
e=abs(np.fft.rfft(ms*np.hanning(2400)[None,:,None],axis=1))**2
for l,h in [(3,12),(12,40),(40,400),(400,1100)]:
 a=e[:,l:h,:].sum(axis=(0,1))
 print(l*10,round(10*np.log10(a[1]/a[0]),1),round(10*np.log10(a.sum()/e[:,3:12,:].sum()),1))
print(np.round(10*np.log10(np.mean(x.reshape(16,-1)**2,axis=1)),1))
