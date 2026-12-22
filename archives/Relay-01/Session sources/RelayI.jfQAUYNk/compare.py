from pathlib import Path
import subprocess as sp,numpy as np
def read(p):return np.frombuffer(sp.check_output(['ffmpeg','-v','error','-i',p,'-f','f32le','-']),'<f4').reshape(-1,2)
def power(x):return 10*np.log10(np.mean(x*x))
def stats(p):
 x=read(p)
 print(p,round(power(x),2))
 for lo,hi in [(0,8),(8,12),(12,16)]:
  y=x[lo*75600:hi*75600].reshape(-1,2100,2)
  s=(np.abs(np.fft.rfft(y*np.hanning(2100)[None,:,None],axis=1))**2).mean(axis=2)/(2100**2*.1875)
  print(lo+1,hi, np.round([10*np.log10(s[:,l:h].sum(1).mean()) for l,h in [(2,6),(6,20),(20,190),(190,524)]],1))
if __name__=='__main__':
 for v in 'GH':stats('/Users/kyle/Documents/Skydive/Relay-01 Project/Relay-01-'+v+'-Test.wav')
 if Path('Relay-01-I/Relay-I-Preview.wav').exists():stats('Relay-01-I/Relay-I-Preview.wav')
