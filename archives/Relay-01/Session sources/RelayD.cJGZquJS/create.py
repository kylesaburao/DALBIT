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
C=[decode((src/(name+'-C.mid')).read_bytes())[0] for name in names[:7]]+[[]]
template=(src/'01-Kick-C.mid').read_bytes()
for i,n in enumerate(names):
 out=[q for q in C[i] if i!=6 or q[0]<63*bar]
 for b in range(65,129):
  def hit(s,p,v,l=55,late=0):
   out.append(((b-1)*bar+120*s+late,p,v,l))
  def copy(source,keep=lambda pos:True,transpose=0,scale=1,gate=None):
   for t,p,v,l in C[i]:
    if t//bar==source-1 and keep(t%bar):
     out.append(((b-1)*bar+t%bar,p+transpose,round(v*scale),l if gate is None else gate))
  phase=(b-1)%8
  if i==0:
   if 73<=b<=96 or b>=113:copy(33+phase)
  elif i==1:
   if b<=72:copy(33+phase,lambda u:(b!=72 or u<1440) and (b<69 or u%480==240),scale=.86)
   elif b<=96 or b>=121:copy(33+phase)
   elif 105<=b<=112:
    for s in ([2,10] if b<109 else [2,6,10,14]):
     if b<112 or s<12:hit(s,60,43+(b-105)*4)
   elif 113<=b<=120:copy(33+phase,lambda u:u%480==240,scale=.72)
  elif i==2:
   if b<=68 or 73<=b<=96 or b>=121:copy(33+phase)
  elif i==3:
   if 73<=b<=96:copy(33+phase)
   elif 97<=b<=112:
    for s,p,v in [(0,60,89),(3,57,56),(6,60,76),(11,62,68),(14,57,60)]:
     if b%2==0 and s in (0,3):continue
     if b==112 and s>=12:continue
     hit(s,p,v,85)
    if b>=105 and b%2==0:hit(8,60,69,74)
    if b in [110,112]:hit(9,62,53,64)
   elif b>=121:copy(33+phase,transpose=3)
  elif i==4:
   if b in (71,72):copy(33+phase,lambda u:b==71 or u<1440)
   elif 73<=b<=96 or b>=113:copy(33+phase)
  elif i==5:
   if b in (65,67):copy(33)
   elif b==68:copy(34)
   elif 73<=b<=88:copy(33+phase)
   elif 89<=b<=92:copy(33+phase,lambda u:u!=840,scale=.87)
   elif b==94:copy(36,scale=.74)
   elif b>=121:copy(33+phase,gate=50)
  elif i==6:
   if 73<=b<=80:copy(49+phase)
   elif 81<=b<=95 or b>=125:copy(57+phase)
  elif i==7 and 81<=b<=112:
   for s in range(16):
    step=(b-81)*16+s
    if step%5 or (b==112 and s>=12):continue
    j=step//5
    p=[53,60,56,55][j%4]
    if j%12==8 or (b>=105 and j%8==0):p+=12
    vel=[69,49,62,45][j%4]+(0 if b<89 else 12 if b<97 else -5 if b<105 else 2+3*(b-105))
    hit(s,p,vel,65 if b<97 else 86 if b<105 else 48)
    if (89<=b<=96 and j%4==2) or (109<=b<=112 and j%2==1):
     if step+2<508:out.append(((b-1)*bar+120*s+240,p,vel-26,44))
 events=[]
 for t,p,v,l in out:events.extend([(t,144,p,v),(t+l,128,p,0)])
 body=template[22:37];last=0
 for t,*e in sorted(events):
  body+=vlq(t-last)+bytes(e);last=t
 body+=vlq(128*bar-last)+b'\xff\x2f\x00'
 f=Path(n+'-D.mid');f.write_bytes(template[:18]+len(body).to_bytes(4,'big')+body)
 read,end=decode(f.read_bytes());assert end==128*bar and read==sorted(out)
 def span(a,b):return [q for q in read if (a-1)*bar<=q[0]<b*bar]
 assert span(1,64)==[q for q in C[i] if i!=6 or q[0]<63*bar]
 assert not [q for q in read if (72*bar-480<=q[0]<72*bar or 112*bar-480<=q[0]<112*bar)]
 if i in (0,4):assert not span(97,112)
 if i not in (0,1,4):assert not span(113,120)
 print(n,len(read),sorted(set(q[1] for q in read)),[len(span(b,b+7)) for b in range(65,129,8)])
