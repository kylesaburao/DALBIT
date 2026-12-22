from timing import *
for f in ['Drums/Hihat/Hihat Closed 909.aif','Drums/Hihat/Hihat Open 909.aif','Drums/Clap/Clap 909.aif','Drums/Tom/Tom 909 Lo 3.wav','Drums/Kick/Kick DM Distorted.wav','Drums/Kick/Kick Rerubbed Punch.wav','Drums/Snare/Snare Roll Taka Natural.wav','Drums/Kick/Kick Slam SP 1.wav']:
 p=lib.parents[1]/'One Shots'/f
 if not p.exists(): print('missing',p);continue
 y=load(p);env=np.max(abs(y),axis=1)
 print(f,len(y)/44100,'-18dB ms',np.flatnonzero(env>env.max()*.126)[0]/44.1,'peak ms',np.argmax(env)/44.1)
