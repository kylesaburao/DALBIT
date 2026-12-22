import numpy as np,subprocess as sp
def load(path):
 return np.frombuffer(sp.check_output(['ffmpeg','-v','error','-i',path,'-ac','1','-ar','44100','-f','f32le','-']),'<f4').astype(float)
x=load('/Users/kyle/Documents/Skydive/Relay-01 Project/Relay-01-C.wav')
for typ,starts in [('Closed',[(4,0,2),(4,0,3),(4,2,1),(32,2,3),(36,1,3),(4,1,2)]),('Open',[(48,1,2),(48,3,2),(56,0,2),(56,3,2)])]:
 y=load('/Applications/Ableton Live 12 Trial.app/Contents/App-Resources/Core Library/Samples/One Shots/Drums/Hihat/Hihat '+typ+' 909.aif')
 for b,k,s in starts:
  t=(b*16+k*4+s)*4725+(354 if s==3 else 0)
  z=x[t-120:t+4100]
  if b>=48:z=z-x[t-120-16*75600:t+4100-16*75600]
  a=np.diff(y[:4000]); c=np.diff(z)
  g=np.correlate(c,a,'valid')/np.sum(a*a)
  print(typ,b+1,k+1,s,round(20*np.log10(abs(g).max()),2),abs(g).argmax(),round(abs(g).max()*np.linalg.norm(a)/np.linalg.norm(c),3))
