from timing import *
y=load(proj/'Relay-01-J-NoBreak.wav')
z=x-y
assert x.shape==y.shape==(1209600,2)
def db(a):return round(float(10*np.log10(np.mean(a*a)+1e-24)),2)
def corr(a,b):return round(float(np.sum(a*b)/np.sqrt(np.sum(a*a)*np.sum(b*b))),4)
def band(x,lo,up):
 n=len(x)
 f=np.fft.rfftfreq(n,1/44100)
 return np.fft.irfft(np.fft.rfft(x,axis=0)*((f>=lo)&(f<up))[:,None],axis=0)
print('I, J, diff 4-14k')
for a,b in [(0,4),(4,8),(12,13),(13,15),(15.75,16)]:
 print(a+1,b,[db(band(t[round(a*bar):round(b*bar)],4000,14000)) for t in [x,y,z]])
print('break repeats',corr(hi(z[:2*bar]),hi(z[4*bar:6*bar])))
r=load(lib/'Top/Ride 140 bpm.wav')
for i in [4,5,6,7,13,14,15]:
 a=y[i*bar:(i+1)*bar]
 start=(i-4 if i<8 else i-8)*bar
 print(i+1,'ride cor',corr(hi(a),hi(r[start:start+bar])), 'attacks',[(float(p),int(q)) for p,q,v in onset(a) if v>.45])
print('break times')
for i in [0,1]:
 print(i+1,[(float(p),int(q)) for p,q,v in onset(z[i*bar:(i+1)*bar]) if v>.32])
