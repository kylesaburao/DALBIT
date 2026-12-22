import numpy as np,subprocess as sp
from pathlib import Path
proj=Path('/Users/kyle/Documents/Skydive/Relay-01 Project')
lib=Path('/Applications/Ableton Live 12 Trial.app/Contents/App-Resources/Core Library/Samples/Loops/Drums')
def load(p):
 return np.frombuffer(sp.check_output(['ffmpeg','-v','error','-i',p,'-ar','44100','-ac','2','-f','f32le','-']),'<f4').reshape(-1,2).astype(float)
x=load(proj/'Relay-01-I-Test.wav')
bar=75600
def hi(x):
 return np.diff(x,n=2,axis=0,prepend=x[0:1].repeat(2,axis=0))
def onset(y):
 z=hi(y)
 e=np.sqrt(np.mean(z[:len(z)//63*63].reshape(-1,63,2)**2,axis=(1,2)))
 f=np.maximum(0,e-np.roll(e,4))
 best=[]
 for i in np.argsort(-f):
  if all(abs(i-j)>38 for j in best) and f[i]>np.max(f)*.17:best.append(i)
 return [(round(i/75,2),round((i-round(i/75)*75)/.7,1),round(f[i]/np.max(f),2)) for i in sorted(best)]
if __name__=='__main__':
 for i in [0,4,5,8,12,13]:
  p=onset(x[i*bar:(i+1)*bar]);print(i+1,p)
