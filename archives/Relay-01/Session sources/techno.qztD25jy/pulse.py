import numpy as np,subprocess as sp
for name in ['SoFar1','Brightness']:
 p=sp.Popen(['ffmpeg','-v','error','-nostdin','-i','/Users/kyle/Downloads/'+name+'.m4a','-ac','1','-ar','8000','-f','f32le','-'],stdout=sp.PIPE)
 rows=[]
 for minute in range(200):
  b=p.stdout.read(8000*60*4)
  if len(b)<8000*30*4: break
  x=np.frombuffer(b,'<f4')
  spec=np.abs(np.fft.rfft(np.lib.stride_tricks.sliding_window_view(x,512)[::40]*np.hanning(512)))
  values=[]
  for s in [spec[:,2:9],spec[:,9:]]:
   env=np.maximum(0,np.diff(np.log1p(s*3),axis=0)).mean(axis=1)
   env-=env.mean()
   ac=np.fft.irfft(abs(np.fft.rfft(env,32768))**2)
   bpm=np.arange(90,181,.05)
   scores=np.mean([np.interp(12000*k/bpm,np.arange(2400),ac[:2400]) for k in range(1,17)],axis=0)/ac[0]
   values.extend([round(float(bpm[scores.argmax()]),2),round(float(scores.max()),3)])
  rows.append([minute,*values])
 p.wait()
 np.savetxt(name+'.csv',rows,delimiter=',',fmt='%g',header='minute,low_bpm,low_score,mid_high_bpm,mid_high_score')
 for i in range(0,len(rows),10):print(name,i,' '.join(str(r[1]) if abs(r[1]-r[3])<.4 else str(r[1])+'/'+str(r[3]) for r in rows[i:i+10]),flush=True)
