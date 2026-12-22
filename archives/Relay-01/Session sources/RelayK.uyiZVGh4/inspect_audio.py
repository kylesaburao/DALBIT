from pathlib import Path
import numpy as np,subprocess as sp
lib=Path('/Applications/Ableton Live 12 Trial.app/Contents/App-Resources/Core Library/Samples')
for f in ['Kick DM Distorted.wav','Kick Hard Vapour.wav','Kick Slam SP 1.wav','Kick Rerubbed Punch.wav','Hihat Closed Dirt 1.wav','Hihat Closed 909.aif','Hihat Open 909.aif','Ride 909.aif','Synth Acid C1.wav','Synth Bass Acid F.aif','Synth Bass Distort.aif','Synth Bass Bit Growl Bass.wav','E-Perc Metal Chop.wav','FX Metallic Charred.wav','Perc Dirty Metal.wav','Blended Metals.wav','Machine Noise Ambient.wav','FX Motor Windup.wav','Wire Shudder.wav','Snare 909 Hard 1.wav','Tom 909 Lo 3.wav','Snare Roll Taka Natural.wav']:
 p=next(lib.rglob(f))
 x=np.frombuffer(sp.check_output(['ffmpeg','-v','error','-i',p,'-ar','44100','-ac','1','-f','f32le','-']),'<f4')
 print(p.relative_to(lib), 'len %.3f onset %.1fms pk %.1f'%(len(x)/44100,np.flatnonzero(abs(x)>abs(x).max()*.125)[0]/44.1,20*np.log10(abs(x).max())), 'rms',np.round(10*np.log10(np.array([np.mean(i*i) for i in np.array_split(x[:44100],5)])+1e-10)).astype(int))
