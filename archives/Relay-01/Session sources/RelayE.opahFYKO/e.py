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
names.append('08-Metal')
D=[decode((src/(name+'-D.mid')).read_bytes())[0] for name in names]
tracks=ET.parse(gzip.open(proj/'Relay-01-D.als')).findall('.//Tracks/MidiTrack')
assert len(tracks)==8
for i,t in enumerate(tracks):
 notes=sorted((round(float(e.get('Time'))*480),int(k.find('MidiKey').get('Value')),int(float(e.get('Velocity'))),round(float(e.get('Duration'))*480)) for k in t.findall('.//KeyTrack') for e in k.findall('.//MidiNoteEvent'))
 assert notes==D[i],names[i]
print('D all matched',sum(map(len,D)))
template=(src/'01-Kick-D.mid').read_bytes()
for i,n in enumerate(names):
 out=D[i].copy()
 for b in range(115,225):
  phase=(b-1)%8
  def hit(s,p,v,l=55,late=0):
   out.append(((b-1)*bar+120*s+late,p,v,l))
  def copy(source,keep=lambda pos:True,shift=0,scale=1,gate=None):
   for t,p,v,l in D[i]:
    if t//bar==source-1 and keep(t%bar):
     out.append(((b-1)*bar+t%bar,p+shift,round(v*scale),l if gate is None else gate))
  if b<=128:
   if i==3 and b in [115,116]:copy(97+b-115,lambda u:u>=720,scale=.76)
   if i==7 and 117<=b<=120:copy(81+b-117,scale=1.18)
   continue
  if i==0:
   if not 161<=b<=164:copy(33+phase)
  elif i==1:
   if b<=160:
    copy(33+phase,lambda t:b!=160 or t<1440)
    if 145<=b<=159:hit(5,60,45+phase,late=10)
   elif b<=164:
    if b<=162:copy(33+phase,lambda t:t%480==240,scale=.76)
   elif b<=216:copy(33+phase,lambda t:b!=168 or t<1440)
   elif b<=220:copy(33+phase,lambda t:t%480==240)
  elif i==2:
   if b<=160 or 169<=b<=216:copy(33+phase)
  elif i==3:
   if b<=144:copy(33+phase,shift=3 if b<=136 else 0)
   elif b<=160:copy(33+phase)
   elif b<=168:copy(97+phase,lambda u:b!=168 or u<1440,scale=.83)
   elif b<=192:copy(33+phase)
   elif b<=200:copy(33+phase,scale=.60)
  elif i==4:
   if 161<=b<=164 or b>208:continue
   copy(33+phase,lambda t:(b not in (160,168,208) or t<1440) and (b<=200 or t%480==240))
  elif i==5:
   if b<=136:copy(33+phase,lambda t:t!=840,gate=58)
   elif 145<=b<=152:copy(33+phase,gate=62)
   elif 153<=b<=160:copy(33+phase,lambda t:t!=840 and b!=160)
   elif b in (163,167):copy(33,scale=.85)
   elif 169<=b<=184:copy(33+phase)
   elif 185<=b<=188:copy(33+phase,lambda t:t!=840,scale=.86)
  elif i==6:
   if 129<=b<=136 or 165<=b<=168 or 193<=b<=200:
    copy(49+phase,lambda t:b!=168 or t<1440)
   elif 137<=b<=159 or 169<=b<=192:
    copy(57+phase,scale=1.12 if 145<=b<=159 else 1)
    if 153<=b<=159 and b%2==0:hit(15,60,42,60)
  elif i==7:
   if b<=144:copy(81+b-129,scale=1.10)
   elif b<=160:copy(81+b-145,lambda t:b!=160 or t<1440,shift=12 if b in (148,156) else 0,scale=1.14)
   elif b<=164:copy(97+b-161,scale=1.12)
   elif 177<=b<=184:copy(81+phase,scale=.95)
 events=[]
 for t,p,v,l in out:events.extend([(t,144,p,v),(t+l,128,p,0)])
 body=template[22:37];last=0
 for t,*e in sorted(events):
  body+=vlq(t-last)+bytes(e);last=t
 body+=vlq(224*bar-last)+b'\xff\x2f\x00'
 f=Path(n+'-E.mid');f.write_bytes(template[:18]+len(body).to_bytes(4,'big')+body)
 read,end=decode(f.read_bytes());assert end==224*bar and read==sorted(out)
 assert set(D[i])<=set(read)
 extra=[t//bar+1 for t,p,v,l in set(read)-set(D[i]) if t<128*bar]
 assert set(extra)==({3:{115,116},7:{117,118,119,120}}.get(i,set()))
 if i in (5,7):assert all(t<192*bar for t,p,v,l in read)
 if i==4:assert all(t<208*bar for t,p,v,l in read)
 if i==0:assert [t for t,p,v,l in read if t>=168*bar]==list(range(168*bar,224*bar,480))
 print(n,len(read),[sum((b-1)*bar<=t<(b+7)*bar for t,p,v,l in read) for b in range(129,225,8)])
