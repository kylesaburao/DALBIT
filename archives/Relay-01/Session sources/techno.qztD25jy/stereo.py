import numpy as np,subprocess as sp
for name in ['SoFar1','Brightness']:
 p=sp.Popen(['ffmpeg','-v','error','-nostdin','-i','/Users/kyle/Downloads/'+name+'.m4a','-ac','2','-ar','24000','-f','f32le','-'],stdout=sp.PIPE)
 data=[]
 n=2400
 w=np.hanning(n)[None,:,None]
 for block in range(800):
  b=p.stdout.read(24000*10*2*4)
  if not b:break
  x=np.frombuffer(b,'<f4')
  x=x[:len(x)//48000*48000].reshape(-1,n,2)
  if not len(x):break
  mid_side=np.stack([(x[:,:,0]+x[:,:,1])/2,(x[:,:,0]-x[:,:,1])/2],axis=2)
  e=np.abs(np.fft.rfft(mid_side*w,axis=1))**2
  bands=[(3,12),(12,40),(40,400),(400,1100)]
  data.extend(np.stack([e[:,a:b,:].sum(axis=1).reshape(-1,10,2).mean(axis=1) for a,b in bands],axis=1))
 p.wait()
 e=np.array(data)
 db=10*np.log10(1e-12+e.sum(axis=2)/(n*n*.1875))
 rel=db-np.median(db,axis=0)
 width=10*np.log10((e[:,:,1]+1e-12)/(e[:,:,0]+1e-12))
 np.savetxt(name+'-stereo.csv',np.c_[np.arange(len(e)),rel,width],delimiter=',',fmt='%.2f',header='second,low_vs_median,lowmid_vs_median,mid_vs_median,high_vs_median,low_side_mid,lowmid_side_mid,mid_side_mid,high_side_mid')
 print(name,len(e),'side/mid global',10*np.log10(e[:,:,1].sum(axis=0)/e[:,:,0].sum(axis=0)),'per-second quartiles',np.percentile(width,[25,50,75],axis=0),flush=True)
 for threshold in [-8,-12]:
  mask=rel[:,0]<threshold
  edges=np.flatnonzero(np.diff(np.r_[False,mask,False])).reshape(-1,2)
  spans=[(b-a,'%d:%02d'%divmod(a,60)) for a,b in edges if b-a>=4]
  print(threshold,'seconds',mask.sum(),'runs >=4s',len(spans),'longest',sorted(spans,reverse=True)[:15],flush=True)
