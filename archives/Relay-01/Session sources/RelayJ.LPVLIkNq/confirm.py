from timing import *
r=load(lib/'Top/Ride 140 bpm.wav')
b=load(lib/'Full/Break Funk Chop 115 bpm.wav')
garage=load(lib/'Full/Garage Room 135 bpm.wav')
def corr(a,b):return round(float(np.sum(a*b)/np.sqrt(np.sum(a*a)*np.sum(b*b))),3)
def trans(y):
 z=hi(y)
 out=[]
 for s in [1,5,9,13]:
  a=round(len(y)*s/16);n=round(len(y)/16)
  v=np.mean(z[a:a+n]**2,axis=1)
  pos=(np.argmax(np.convolve(v,np.ones(110),'valid'))+55)/n
  out.append(round(float(pos*107.143),1))
 return out
for a in [0,1]:
 print('break',a,trans(b[a*92035:(a+1)*92035]))
 for i in [0,4,8,13] if not a else [1,5,9,12]:
  print(i+1,trans(x[bar*i:bar*(i+1)]),corr(hi(x[bar*a:bar*(a+1)]),hi(x[bar*i:bar*(i+1)])))
for i in [1,3,5,7]:
 t=i*bar+47250
 print('Garage room',i+1,corr(hi(garage[33075:33075+5600]),hi(x[t:t+5600])))
