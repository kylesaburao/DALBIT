from timing import *
r=load(lib/'Top/Ride 140 bpm.wav')
b=load(lib/'Full/Break Funk Chop 115 bpm.wav')
def corr(a,b):return np.sum(a*b)/np.sqrt(np.sum(a*a)*np.sum(b*b))
def db(a):return round(float(10*np.log10(np.mean(a*a))),2)
print(len(r),len(b))
for i in range(4):
 a=hi(x[i*bar:(i+1)*bar]);d=hi(x[(i+4)*bar:(i+5)*bar]); rr=hi(r[i*bar:(i+1)*bar])
 print(i+1,'vs',i+5,'corr',round(corr(a,d),4),'delta',round(db(d-a)-db(d),1),'with ride diff',round(corr(d-a,rr),3),'ride in first',round(corr(a,rr),3))
 print('ride onsets',[(round(float(p),2),int(q)) for p,q,v in onset(r[i*bar:(i+1)*bar]) if v>.27])
def offsets(z):
 s=hi(z); out=[]
 for i in range(8):
  f=s[i*len(s)//8:(i+1)*len(s)//8]
  x=np.mean(f[:len(f)//50*50].reshape(-1,50,2)**2,axis=(1,2))
  j=np.argmax(np.convolve(x,np.ones(3),'valid'))
  out.append(round(float((j+1)/len(x)*428.57)))
 return out
print('peak ms by beat, raw break scaled to 140',offsets(b))
print('I bars 1/2,5/6,9/10',*[offsets(x[i*bar:(i+2)*bar]) for i in [0,4,8]])
print('ride',offsets(r[:bar*2]))
