from pathlib import Path
import gzip,xml.etree.ElementTree as ET,io,hashlib
src=Path('/Users/kyle/Downloads/MOONLIGHT-Techno/Relay-01')
proj=Path('/Users/kyle/Documents/Skydive/Relay-01 Project')
def digest(f):return hashlib.sha256(f.read_bytes()).hexdigest()
Path('before').write_text(''.join(digest(f)+'  '+str(f)+'\n' for f in sorted(src.glob('*.mid'))))
def decode(d):
 assert d[:18]==bytes.fromhex('4d546864000000060000000101e04d54726b') and int.from_bytes(d[18:22],'big')==len(d)-22
 s=io.BytesIO(d[22:]); tick=0; active={};notes=[];meta=[]
 while True:
  delta=0
  while True:
   a=s.read(1)[0];delta=delta*128+(a&127)
   if a<128:break
  tick+=delta
  op,p,v=s.read(3)
  if op==255:
   if p==47:
    assert not active and not s.read() and v==0
    assert meta==[(0,81,bytes.fromhex('068a1b')),(0,88,bytes([4,2,24,8]))]
    return sorted(notes),tick
   meta.append((tick,p,s.read(v)))
  elif op==144:
   assert p not in active and 0<v<128
   active[p]=(tick,v)
  else:
   assert op==128 and v==0
   start,vel=active.pop(p);assert tick>start
   notes.append((start,p,vel,tick-start))
def vlq(n):
 a=[n&127]
 while n>=128:
  n>>=7;a.insert(0,128|(n&127))
 return bytes(a)
bar=1920
names=['01-Kick','02-Hat','03-Rim','04-Tom','05-Bass','06-Brass','07-Open-Hat']
def get(name):
 d=(src/(name+'.mid')).read_bytes()
 notes,end=decode(d);assert end==8*bar
 return notes
B=[get(n+('-B' if i in (1,5) else '')) for i,n in enumerate(names[:6])]
A=get('06-Brass')
def live(name):
 tracks=ET.parse(gzip.open(proj/name)).findall('.//Tracks/MidiTrack')
 return [sorted((round(float(e.get('Time'))*480),int(k.find('MidiKey').get('Value')),int(float(e.get('Velocity'))),round(float(e.get('Duration'))*480)) for k in t.findall('.//KeyTrack') for e in k.findall('.//MidiNoteEvent')) for t in tracks]
assert live('Relay-01-B.als')==B
assert live('Relay-01.als')[5]==A
template=(src/'01-Kick.mid').read_bytes()
for i,n in enumerate(names):
 out=[]
 for b in range(1,65):
  if b<[1,5,9,17,33,29,49][i]:continue
  if i==6:
   for beat in ([1,3] if b<57 else range(4)):
    out.append(((b-1)*bar+beat*480+240,60,([46,50] if b<57 else [56,62,54,64])[beat%2 if b<57 else beat],120))
   continue
  if i==5 and b>=63:continue
  for t,p,v,l in (A if i==5 and b<33 else B[i]):
   if t//bar!=(b-1)%8:continue
   pos=t%bar
   if i in [1,4] and b==48 and pos>=1440:continue
   if i==5 and b in [41,43] and pos==840:continue
   if i==3 and b<=24:v=(v+1)//2
   out.append(((b-1)*bar+pos,p,v,l))
 events=[]
 for t,p,v,l in out:events.extend([(t,144,p,v),(t+l,128,p,0)])
 body=template[22:37];last=0
 for t,*e in sorted(events):
  body+=vlq(t-last)+bytes(e);last=t
 body+=vlq(64*bar-last)+bytes([255,47,0])
 f=Path(n+'-C.mid');f.write_bytes(template[:18]+len(body).to_bytes(4,'big')+body)
 read,end=decode(f.read_bytes());assert end==64*bar and read==sorted(out)
 def span(lo,hi):return [(t-(lo-1)*bar,p,v,l) for t,p,v,l in read if (lo-1)*bar<=t<hi*bar]
 assert span(33,40)==(B[i] if i<6 else [])
 if i==5:
  assert span(29,32)==[(t-4*bar,p,v,l) for t,p,v,l in A if t>=4*bar]
  assert span(41,48)==[note for note in B[i] if note[0] not in [840,4680]]
  assert not span(63,64)
 if i in [1,4]:assert span(41,48)==[note for note in B[i] if note[0]<8*bar-480]
 if i==0:assert [x[0] for x in read]==list(range(0,64*bar,480))
 print(f,len(read),[len(span(b,b+7)) for b in range(1,65,8)])
