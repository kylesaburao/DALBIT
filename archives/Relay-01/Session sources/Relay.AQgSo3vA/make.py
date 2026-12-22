from pathlib import Path
import struct
def vlq(n):
 a=[n&127]
 while n>127:
  n>>=7
  a.insert(0,128|(n&127))
 return bytes(a)
tracks=['Kick','Hat','Rim','Tom','Bass','Brass']
ev=[[] for _ in tracks]
for b in range(8):
 def hit(i,s,v,p=60,l=55,late=0):
  t=1920*b+120*s+late
  ev[i].extend([(t,144,p,v),(t+l,128,p,0)])
 for s in (0,4,8,12):hit(0,s,115 if s==0 else 111)
 for s,v in [(2,88),(3,39),(6,74),(9,44),(10,92),(14,78)]:hit(1,s,v+(4 if b%2 else 0),late=9 if s%2 else 0)
 if b>=4:hit(1,7,54,late=9)
 for s in ([3,10] if b%2 else [5,11]):hit(2,s,66 if s<8 else 81,late=6)
 if b%2==0:
  hit(3,13,103,60,96);hit(3,15,74,57,82)
 else:
  if b==7:hit(3,14,84,62,96)
  for s,v in [(1,93),(4,79)]:
   for p in ([53,60,68] if s==1 else [53,60,67]):hit(5,s,v,p,75 if s==1 else 100)
 for s,p,v in ([(2,29,104),(7,29,78),(10,36,93)] if b%2==0 else [(3,29,91),(6,29,101),(10,32,87),(14,29,85)]):
  if b==7 and s==14:continue
  hit(4,s,v,p,90 if s in (2,6,10) else 72)
for i,name in enumerate(tracks):
 body=b'\0\xff\x51\x03'+(428571).to_bytes(3,'big')+b'\0\xff\x58\x04\x04\x02\x18\x08'
 t=0
 for time,op,p,v in sorted(ev[i]):
  body+=vlq(time-t)+bytes([op,p,v]);t=time
 body+=vlq(15360-t)+b'\xff\x2f\x00'
 Path(f'Relay-01/{i+1:02}-{name}.mid').write_bytes(b'MThd'+struct.pack('>IHHH',6,0,1,480)+b'MTrk'+struct.pack('>I',len(body))+body)
