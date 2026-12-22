import subprocess as sp,numpy as np
def read(n):
 return np.frombuffer(sp.check_output(['ffmpeg','-v','error','-i','/Users/kyle/Documents/Skydive/Relay-01 Project/Relay-01-'+n+'.wav','-f','f32le','-']),'<f4').reshape(-1,75600,2)
x=read('D'); c=read('C')
def rms(z):return 10*np.log10(np.mean(z*z))
for a,b in [(1,16),(17,32),(33,48),(49,63),(64,64),(65,72),(73,80),(81,88),(89,96),(97,104),(105,112),(113,120),(121,128)]:
 z=x[a-1:b];print(a,b,round(float(rms(z)),2),round(float(20*np.log10(abs(z).max())),2),round(float(rms(z)-rms(c[a-1:b])),2) if b<=64 else '')
print('peak time',abs(x).argmax()/88200)
