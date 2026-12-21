// Brief 88. Snapshot states only. All navigation stays inside the local canvas.
(() => {
const css = document.createElement('style')
css.textContent = `
.act-grid {display:grid;gap:8px;grid-template-columns:repeat(var(--cols),minmax(0,1fr))}
.act-grid > * {min-width:0}
.act-tag {display:flex;align-items:center;gap:8px;font-size:12px;letter-spacing:.08em}
.act-figure {font-size:28px;letter-spacing:-.04em;font-weight:550;line-height:1.36;font-variant-numeric:tabular-nums}
.act-rule {height:1px;flex:none;background:var(--edge);margin:4px 0}
.act-channel {position:relative;display:grid;grid-template-columns:1fr 1fr;gap:48px}
.act-channel:before {content:"";position:absolute;left:50%;inset-block:0;width:1px;background:var(--edge)}
.act-channel .act-tag,.act-deck .act-tag {font-size:16px;font-weight:600}
.act-channel .act-slit {background:var(--ring)}
.act-channel > .stack > .stack .act-tag {font-size:12px;font-weight:500}
.act-deck .item {font-size:15px;letter-spacing:0}
#game .act-deck .act-wave {display:block;object-fit:fill}
#game .act-close {padding:0 12px}
#game.compact .act-deck .act-jog {display:none}
#game.compact .act-deck .act-tag {font-size:14px}
#game.compact .act-deck .btn {padding-inline:8px}
#game.compact .act-deck {gap:8px}
#game.compact .act-wave {height:28px}
#game.compact .act-channel {gap:32px}
.act-badge {display:flex;justify-content:center;align-items:center;border-radius:50%;border:1px solid var(--edge);width:36px;height:36px}
.act-side {position:absolute;left:24px;top:calc(50% + 20px);transform:translateY(-50%);padding:16px;width:280px;border-radius:24px}
.compact .act-side {left:63px;padding:12px;width:256px}
.act-route {width:100%;height:56px;display:block}
.act-deck {border:1px solid var(--edge);padding:12px;border-radius:18px;background:#ffffff05}
.act-jog {display:flex;gap:16px;align-items:center;justify-content:center}
.act-jog svg {flex:none}
.act-wave {width:100%;height:52px;display:block}
.act-rank {display:flex;align-items:center;gap:12px;padding:4px 0}
.act-rank > :last-child {margin-left:auto}
.act-slit {width:100%;height:4px;border-radius:4px;background:var(--edge);position:relative;margin:12px 0}
.act-slit:before {content:'';position:absolute;left:var(--at);width:8px;height:24px;top:-10px;border-radius:3px;background:var(--led)}
.act-slit:after {content:'';position:absolute;left:50%;height:12px;top:-4px;width:1px;background:var(--dim)}
.compact .act-wave {height:36px}
.compact .act-jog > svg {width:68px;height:68px}
.compact .act-deck {padding:8px}
.compact .act-grid.act-dual {grid-template-columns:1fr}
`
document.head.append(css)
const grid = (n,items) => `<div class="act-grid" style="--cols:${n}">${items.join('')}</div>`
const pair = (...items) => grid(2,items)
const tag = words => `<span class="act-tag">${words}</span>`
const hint = words => `<span class="hint">${words}</span>`
const big = words => `<span class="act-figure">${words}</span>`
const line = (l,r) => `<div class="spread">${l}${r}</div>`
const stack = s => `<div class="stack">${s}</div>`
const rule = '<div class="act-rule"></div>'
const main = (l,id) => btn(l,id,'primary')
const danger = (l,id) => btn(l,id,'danger')
const disabled = l => btn(l,'','disabled')
const back = id => btn(icon('left')+' BACK',id,'tertiary')
const coin = n => icon('moon',16)+' '+n
const side = s => `<section class="glass stack act-side">${s}</section>`
const vec = (w,h,body,cls='') => `<svg class="${cls}" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`
const door = open => vec(26,22,`<path stroke-width="1.8" d="M13 2v18M${open?'9 5l-6 6 6 6M17 5l6 6-6 6':'3 5l6 6-6 6M23 5l-6 6 6 6'}"/>`)
const travel = (id,label,render,note) => register(id,'Transit',label,render,note)
const floors = [['151','MOONLIGHT'],['150','LOWER'],['G','STREET']]
for (const [id,here,to] of [['lift','150','151'],['lower','151','150'],['ground','150','G'],['arrive','LOADING','151'],['openlift','151',''],['closedlift','150','']]) {
  travel(id, 'Lift / '+({lift:'Ascent',lower:'Descent',ground:'Street',arrive:'Loading',openlift:'Doors open',closedlift:'Doors closed'})[id], () => {
    const up = to==='151'
    const arrow = vec(24,24,`<path fill="currentColor" transform="rotate(${up?0:180} 12 12)" d="M10 5Q12 2 14 5L22 18Q23 20 20 20H4Q1 20 2 18Z"/>`)
    return side(line(tag('LIFT'),`<div class="line">${big(here)}${to && here!=='LOADING'?arrow:''}</div>`)+
      floors.map(([no,place],i)=> {
        const content = `<span class="spread" style="width:100%"><span style="text-align:left;width:36px">${no}</span><span>${place}</span><span style="width:20px">${to===no?icon('check',18):''}</span></span>`
        return btn(content,['lift','lower','ground'][i],to===no?'primary':'secondary')
      }).join('')+pair(btn(door(true)+' OPEN','openlift'),btn(door(false)+' CLOSE','closedlift')))
  },'Passenger bank. Calls stay lit until served. Service cars omit G. The car supplies the stops and doors. On arrival the floor changes to LOADING. The sample door keys preview stationary states.')
}
const route = x => vec(224,56,`<path d="M6 46H218" stroke-dasharray="1 6" opacity=".4"/><path d="M6 46 C68 -8 156 -8 218 46" opacity=".45"/><path d="M6 46 C68 -8 156 -8 218 46" pathLength="100" stroke-dasharray="${x} 100" stroke-width="2"/><circle cx="6" cy="46" r="4" fill="currentColor"/><circle cx="218" cy="46" r="4" stroke-width="2"/>`,'act-route')
for(const [id,state,time,x] of [['skycar','LEAVING IN','0:04',0],['holding','WAITING FOR PAD','',0],['flying','ARRIVING IN','0:18',48],['skipping','SKIPPING','0:15',58],['skipfailed','SKIP FAILED','0:15',58],['touchdown','ARRIVING IN','0:02',96],['landed','LANDED','',100],['returning','LEAVING IN','0:05',0],['returnflight','ARRIVING IN','0:12',60]]) {
  const home = id.startsWith('return')
  travel(id,'Sky car / '+(home?'Return ':'')+(id==='touchdown'?'Descent':state.toLowerCase()),()=>side(
    line(tag('SKY CAR'),hint(home?'SKY GARDEN':'MOONLIGHT'))+
    big(home?'MOONLIGHT':'SKY GARDEN')+route(x)+line(tag(state),big(time))+
    (state==='LEAVING IN'?main('RIDE NOW',home?'returnflight':'flying'):id==='landed'?btn('RIDE TO MOONLIGHT','returning'):id==='skipping'?disabled('SKIP'):btn('SKIP','idle'))
  ),'Seated rider only. The clock follows the server. E or gamepad X activates the action. Skip exits only this rider at the destination. Hold and flight use the same slot.')
}
for (const failed of [false,true]) {
  travel(failed?'skypickfailed':'skypick',failed?'Sky car / Destination refused':'Sky car / Destinations',()=>side(
    tag('SKY CAR')+rule+
    (failed?'<div role="status" class="line" style="height:44px;justify-content:center">RIDE FAILED</div>':btn('SKY GARDEN','skypickfailed'))+
    btn('MOONLIGHT','returning')
  ),'Illustrative multi-bay route from a hypothetical third bay. Current routes have a single destination. A refusal replaces only the chosen action for three seconds, then restores that destination.')
}
// SkyCarVipFlow fixes the two slots even when the second has no action.
const vip=(id,state,first,second='',locked=false)=>travel(id,'VIP / '+state,()=>panel('VIP',route(id==='vipout'?100:0),'<div class="stack svc-vip">'+first+second+'</div>',locked?'VIP only':'VIP','svc-vip-panel'),
 'GET VIP displays the configured R$ 499 pass. Only Roblox can authorize a purchase. No sale or platform request is made by this board. Send away acts immediately.')
const notice=txt=>'<div class="notice" role="status">'+txt+'</div>'
const summon=main('Summon sky car','vippending')
const waiting=disabled('Summon sky car   0:24')
vip('vip','Ready',summon)
vip('vipout','Car out',waiting,btn('Send away','vipsending'))
vip('vipsending','Sending',waiting,disabled('Sending…'))
vip('sentcar','Car sent away',waiting,notice('Car sent away'))
vip('vippending','Summoning',disabled('Summoning…'))
vip('viperror','No open spot',notice('No open spot'),summon)
vip('viplocked','VIP only',disabled('Summon sky car'),btn('Get VIP   R$ 499','viprequest','robux'),true)
vip('viprequest','Platform request',disabled('Summon sky car'),notice('Waiting for Roblox'),true)
for (const [id,state,speed,h,clear] of [['pilot','CRUISE',31,118,86],['boost','BOOST',64,118,86],['climb','CLIMB',31,310,278],['low','HOVER',0,35,3],['high','TOO HIGH',31,118,86],['locked','LOCKED',31,118,86],['limit','TURN BACK',9,742,710]]) {
 travel(id,'Pilot / '+state,()=>side(line(tag('SKY CAR'),tag(state))+
 pair(stack(hint('SPEED')+big(speed+' M/S')),stack(hint('HEIGHT')+big(h+' M')))+
 line(hint(clear+' M BELOW'),icon('down'))+
 grid(3,[btn('UP','climb'),btn('DOWN','low'),btn('BOOST','boost')])+
 pair(btn(icon('lock',16)+(id==='locked'?' LOCKED':' LOCK'),id==='locked'?'pilot':'locked'),btn('EXIT',id==='low'?'idle':'high'))),
 'Readout shows both altitude and clearance. Touch UP, DOWN and BOOST are holds. L locks seats. Space exits near the surface. Jump and run hide during flight.')
}

const work = (id,label,render,note='')=>register(id,'Work',label,render,note)
const groups = [
 ['KITCHEN',[['COOK','shift'],['PASS','passjob']]],
 ['FLOOR',[['SERVER','trayjob'],['LOWER SERVER'],['RUNNER','runjob']]],
 ['BARS',[['GLASS BAR','barjob'],['UMBRA BAR','barlock'],['CART']]],
 ['CLUB',[['ECLIPSE BAR','barlock'],['HALL DJ','dj']]],
 ['FRONT',[['HOST','hostjob'],['VIP HOST'],['SECURITY'],['COAT CHECK']]]
]
work('work','Clock in',()=>panel('WORK',groups.map(([g,roles])=>stack(tag(g)+pair(...roles.map(([role,id])=>id?row(role,id==='dj'?'JOIN DJ LINE':id==='barlock'?'LOCKED':'OPEN',id):disabled(role+'  /  FULL'))))).join(''),btn('CLOSE','idle','tertiary'),'CLOCK IN','wide'),'Role availability follows the clock. A full station has no action. Hall DJ enters the line. The role screen is a modal at the punch clock.')
const shiftHead = role => line(tag('ON SHIFT'),hint(role))
let shiftReturn='shift'
const roleByJob={shift:'CREW COOK',passjob:'PASS',passticket:'PASS',passcalled:'PASS',passempty:'PASS',trayjob:'CREW SERVER',runjob:'CREW RUNNER',barclosed:'GLASS BAR'}
document.addEventListener('click',e=>{
 if(e.target.closest('[data-go="clockout"]')) shiftReturn=game.dataset.state
},true)
const clockOut = danger('CLOCK OUT','clockout')
const steps = (labels,at) => grid(labels.length,labels.map((s,i)=>stack(`<span style="height:3px;border-radius:4px;background:${i===at?'var(--led)':'var(--edge)'}"></span>`+(i===at?tag(s):hint((i<at?'✓ ':'')+s)))))
work('shift','Cook / Active step',()=>side(shiftHead('CREW COOK')+rule+line(big('COOK'),hint('TABLE 08'))+tag('KIMCHI JJIGAE')+steps(['ADD','SIMMER','LADLE'],1)+rule+clockOut),'Use station prompts in the world. The steps record progress. Group the persistent shift and the job when space is tight.')
work('clockout','End shift',()=>panel('CLOCK OUT?',row('ON SHIFT',roleByJob[shiftReturn]),pair(btn('STAY',shiftReturn),danger('CLOCK OUT','clockedout'))))
work('clockedout','Shift ended',()=>side(line(tag('CLOCKED OUT'),icon('check'))),'Transient confirmation. The shift reservation clears.')
work('passjob','Pass / Select plate',()=>panel('PASS',tag('PLATES')+btn('KIMCHI JJIGAE','passticket')+rule+tag('TICKETS')+row(icon('moon',16)+' KIMCHI JJIGAE','TABLE 08')+btn('CALL','passcalled'),clockOut,'ON SHIFT'))
work('passticket','Pass / Match ticket',()=>panel('PASS',tag('PLATES')+btn(icon('check')+' KIMCHI JJIGAE','passjob')+rule+tag('TICKETS')+row(icon('moon',16)+' KIMCHI JJIGAE','TABLE 08','passempty')+btn('CALL','passcalled'),clockOut,'ON SHIFT'),'The crescent marks a player table. A wrong match flashes both rings without consuming either.')
work('passcalled','Pass / Called',()=>side(shiftHead('PASS')+row('TABLE 08','CALLED')+clockOut))
work('passempty','Pass / Empty',()=>side(shiftHead('PASS')+rule+tag('NOTHING AT THE PASS')+clockOut))
work('hostjob','Host / Assign table',()=>panel('HOST',line(tag('MINSEO'),hint('TABLE FOR 4'))+pair(btn('TABLE 08','hostempty'),btn('TABLE 12','hostempty'))+rule+line(tag('JISU'),hint('TABLE FOR 6'))+hint('NO TABLE FREE'),btn('CLOSE','idle','tertiary'),'ON SHIFT'),'The host tablet lists waiting parties in arrival order. A press assigns one available table.')
work('hostempty','Host / Empty',()=>panel('HOST',tag('NO PARTIES WAITING'),btn('CLOSE','idle','tertiary'),'ON SHIFT'))
for (const [id,role,verb] of [['runjob','RUNNER','RUN'],['trayjob','SERVER','DELIVER']]) work(id,role,()=>side(shiftHead('CREW '+role)+rule+line(big(verb),hint('TABLE 08'))+tag('KIMCHI JJIGAE')+rule+clockOut))
work('barlock','Role / Locked',()=>panel('BARTENDER',row('BALANCE',coin('580'))+row('PRICE',coin('1,000')),disabled('NEED 420 MORE')+back('work'),'LOCKED'),'Policy-hidden Robux path. Keep the free progression route visible.')
const staff = (id,label,render,note='')=>register(id,'Staff',label,render,note)
const staffGroups = [
 ['EVERYWHERE',[['TIME','NIGHT'],['RAIN','AUTO'],['DRONES','READY'],['SKY CARS','2 OUT'],['BANNER','']]],
 ['VENUES',[['MUSIC','4 PLAYING'],['CROWD','AUTO'],['LIGHTS','AUTO'],['LASERS','AUTO']]],
 ['PEOPLE',[['VISIT',''],['TELEPORT','']]]
]
const staffId = l=>'staff'+l.replaceAll(' ','').toLowerCase()
staff('staff','Dashboard',()=>panel('STAFF',staffGroups.map(([g,rows])=>stack(tag(g)+pair(...rows.map(([l,v])=>row(l,v,staffId(l)))))).join(''),'','STAFF ONLY','wide'),'Staff-only disc. Category summaries use server state. Return restores category focus and scroll position.')
const dials = {
 TIME:['SUNRISE','NOON','GOLDEN','SUNSET','BLUE','NIGHT','CYCLE'],
 RAIN:['ON','OFF','AUTO','STORM'], DRONES:['START','STOP'],
 CROWD:['AUTO','OFF','LOW','NIGHT','FULL'],
 LIGHTS:['BLACKOUT DROP','STROBE BURST','LASER SWEEP','FOG BLAST','AUTO','CONFETTI'],
 LASERS:['FAN','GROUP','VENUE'], TELEPORT:['151 MOONLIGHT','150 LOWER','G STREET','SKY GARDEN']
}
const skyDial = idx=>vec(320,56,`<path d="M8 48Q160 -32 312 48M8 48H312" opacity=".35"/>`+Array.from({length:6},(_,i)=>`<circle cx="${8+304*i/5}" cy="${48-160*(i/5)*(1-i/5)}" r="${i===idx?7:3}" fill="currentColor"/>`).join(''),'act-route')
for(const [l,opts] of Object.entries(dials)){
 const venue=['CROWD','LIGHTS','LASERS'].includes(l)
 let choice=({TIME:'NIGHT',RAIN:'AUTO',LIGHTS:'AUTO',CROWD:'AUTO',DRONES:'READY'})[l]||''
 const id=staffId(l)
 staff(id,l,()=>panel(l,(l==='TIME'?skyDial(opts.indexOf(choice)):'')+(venue?row('VENUE','ECLIPSE'):'')+
 pair(...opts.map(opt=>`<div data-cue="${opt}" class="stack">${btn((choice===opt?icon('check',16):'')+opt,id,opt==='STOP'?'danger':'secondary')}</div>`)),back('staff'),choice||'STAFF'),'Local cue preview. Selected rings represent acknowledged settings. Momentary lighting cues return to AUTO. Venue shown is ECLIPSE.')
 document.addEventListener('click',event=>{
   const cue=event.target.closest('[data-cue]')
   if(cue?.querySelector('[data-go]')?.dataset.go===id) choice=cue.dataset.cue
 },true)
}
const staffCar = (name,count,one=false)=>stack(line(tag(name),hint('VIP  /  '+count+' OF 6'))+danger('SEND AWAY',one?'staffasklast':name==='Sora'?'staffask2':'staffask'))
staff('staffskycars','Sky cars',()=>panel('SKY CARS',staffCar('Dragonfly_Hanwoo_99x',5)+rule+staffCar('Sora',2),back('staff'),'2 OUT'))
staff('staffask','Sky cars / Confirm',()=>panel('SEND AWAY?',row('PILOT','Dragonfly_Hanwoo_99x')+row('RIDERS','5 / 6'),pair(btn('NO','staffskycars'),danger('YES','staffsent')),'SKY CAR'))
staff('staffsent','Sky cars / Sent',()=>panel('SKY CARS',row('Dragonfly_Hanwoo_99x','SENT')+staffCar('Sora',2,true),back('staff'),'1 OUT'))
staff('staffask2','Sky cars / Sora',()=>panel('SEND AWAY?',row('PILOT','Sora')+row('RIDERS','2 / 6'),pair(btn('NO','staffskycars'),danger('YES','staffsent2')),'SKY CAR'))
staff('staffasklast','Sky cars / Last',()=>panel('SEND AWAY?',row('PILOT','Sora')+row('RIDERS','2 / 6'),pair(btn('NO','staffsent'),danger('YES','staffempty')),'SKY CAR'))
staff('staffsent2','Sky cars / Sora sent',()=>panel('SKY CARS',row('Sora','SENT')+tag('1 OUT'),back('staff'),'STAFF'))
staff('staffempty','Sky cars / Empty',()=>panel('SKY CARS',row('Sora','SENT')+tag('NO CARS OUT'),back('staff'),'0 OUT'))
staff('staffmusic','Music',()=>panel('MUSIC',row('HALL','PLAYING')+tag('Smooth Horizon')+pair(btn('PAUSE','staffpaused'),btn('SKIP','staffnext')),back('staff'),'STAFF'))
staff('staffnext','Music / Next',()=>panel('MUSIC',row('HALL','PLAYING')+tag('Serenity Bay')+btn('SKIP','staffmusic'),back('staff'),'STAFF'))
staff('staffpaused','Music / Paused',()=>panel('MUSIC',row('HALL','PAUSED')+tag('Smooth Horizon')+main('RESUME','staffmusic'),back('staff'),'STAFF'))
staff('staffbanner','Banner',()=>panel('BANNER','<input aria-label="Banner" style="height:44px;border-radius:12px;padding:12px;background:transparent;border:1px solid var(--dim);color:var(--led);font:inherit;width:100%" value="WELCOME TO MOONLIGHT">'+main('SEND','staffposted'),back('staff'),'STAFF'))
staff('staffposted','Banner / Live',()=>panel('BANNER',row('WELCOME TO MOONLIGHT','LIVE'),back('staff'),'STAFF'),'Static example. Messages are never transmitted.')
staff('staffvisit','Visit',()=>panel('VISIT',btn('RANDOM','staffwaiting'),back('staff'),'STAFF'))
staff('staffwaiting','Visit / Queued',()=>panel('VISIT',row('RANDOM','WAITING'),back('staff'),'STAFF'))

const dj = (id,label,render,note='')=>register(id,'DJ',label,render,note)
const next = row('NEXT','SORA')
const join = main('JOIN DJ LINE','queued')
const skip = danger('SKIP DJ','askskip')
const voteButtons = pair(danger('YES','voted'),btn('NO','votedno'))
for(const [id,label,status,body,actions] of [
 ['dj','Line','4 IN LINE',next+join,skip],
 ['djload','Loading','','LOADING',''],
 ['djempt','Free','DECKS FREE',join,''],
 ['djerror','Failed',"COULDN’T JOIN",next+join,skip],
 ['queued','Waiting','5 IN LINE',next+row('YOUR PLACE',big('5TH'))+btn('LEAVE DJ LINE','leavequeue'),skip],
 ['leavequeue','Leave line','5 IN LINE',row('LEAVE DJ LINE?','5TH'),pair(btn('STAY','queued'),danger('LEAVE','dj'))],
 ['called','Called','4 IN LINE',row("YOU’RE UP",big('0:42')),main('TAKE THE DECKS','decks')],
 ['askskip','Start vote','4 IN LINE',next+disabled('JOIN DJ LINE')+rule+tag('START A SKIP VOTE?'),pair(btn('CANCEL','dj'),danger('VOTE YES','voted'))],
 ['vote','Vote','4 IN LINE',next+join+rule+line(tag('SKIP DJ?'),big('0:14')),voteButtons],
 ['voted','Voted yes','4 IN LINE',next+join+rule+line(tag('SKIP DJ?'),big('0:12')),row('YES 3 OF 5 NEEDED','VOTED')],
 ['votedno','Voted no','4 IN LINE',next+join+rule+line(tag('SKIP DJ?'),big('0:12')),row('YES 2 OF 5 NEEDED','VOTED')],
 ['voteresult','Result','4 IN LINE',next+join,tag('VOTE FAILED')],
 ['inviteb2b','Guest','4 IN LINE',next+join+rule+line(tag('B2B INVITE'),big('0:18')),pair(btn('DECLINE','dj'),btn('ACCEPT','decks'))],
 ['djlocked','Locked','DJ ROLE LOCKED',btn('UNLOCK  '+coin('2,500'),'djbuy','spend')+btn('VIEW DJ PASS','store'),skip],
 ['djbuy','Confirm','UNLOCK',row('UNLOCK DJ?',coin('2,500'))+row('BALANCE',coin('3,800'))+row('AFTER',coin('1,300')),pair(btn('CANCEL','djlocked'),btn('CONFIRM  '+coin('2,500'),'dj','spend'))],
 ['djbar','Barred','LINE PAUSED',disabled('BACK IN 14:20'),'']
]) dj(id,label,()=>panel('DJ LINE',body,actions,status),'The queue never identifies the current DJ. The call and vote clocks are server-owned. A vote records one ballot. The skip initiator votes yes.')
const wave = seed=>vec(280,52,Array.from({length:92},(_,i)=>{
 const h = 2+Math.abs(Math.sin(i*2.2+seed)*Math.cos(i*.12+seed))*20
 return `<path d="M${i*3+2} ${26-h}v${2*h}" stroke-width="2" opacity="${i<44?.42:.95}"/>`
}).join('')+'<path d="M133 1V51" stroke-width="2"/><path d="M128 1h10l-5 6z" fill="currentColor"/>','act-wave').replace('viewBox','preserveAspectRatio="none" viewBox')
const jog = (angle,letter)=>vec(96,96,`<circle cx="48" cy="48" r="46" opacity=".35"/><circle cx="48" cy="48" r="32" opacity=".25"/><circle cx="48" cy="48" r="22" opacity=".08" fill="currentColor"/>`+Array.from({length:60},(_,i)=>`<path d="M48 6v${i%5?3:7}" opacity="${i%5?.4:1}" transform="rotate(${6*i} 48 48)"/>`).join('')+`<path stroke-width="3" d="M48 16v8" transform="rotate(${angle} 48 48)"/><text x="48" y="54" stroke="none" fill="currentColor" text-anchor="middle" font-size="18">${letter}</text>`)
const deck = (a,playing)=>`<div class="act-deck stack">`+
 line(tag(a?'DECK A':'DECK B'),hint(a?'ON AIR':playing?'IN MIX':'CUE'))+
 line('<span class="item">'+(a?'Smooth Horizon':'Serenity Bay')+'</span>',hint(a?'1:48':'0:06'))+
 wave(a?0:8)+`<div class="act-jog">${jog(a?120:330,a?'A':'B')}${stack(hint('BPM')+big(a?'124':'122'))}</div>`+
 pair(btn('CUE',a?'cues':'cuesb'),btn(a||playing?icon('pause',16)+' PAUSE':icon('play',16)+' PLAY',a?'pauseda':playing?'decks':'playingb',!a&&!playing?'primary':'secondary'))+
 '<div class="svc-bank">'+grid(3,[btn('SYNC',a?'synca':'syncb'),btn('LOAD',a?'cratea':'crate'),btn('TOOLS',a?'toolsA':'toolsB')])+'</div>'+'</div>'
const deckNav = id=>tabs([['DECKS','decks'],['MIXER','mixdesk'],['TRACKS','crate']],id)
const channel = (...strips)=>'<div class="act-channel">'+strips.join('')+'</div>'
const fader = (name,at)=>stack(line(tag(name),hint(at+'%'))+`<div class="act-slit" style="--at:${at}%"></div>`)
for (const [id,title] of [['decks','Performance'],['playingb','Blend']]) dj(id,title,()=>panel('HALL DECKS',deckNav('decks')+pair(deck(true,true),deck(false,id==='playingb'))+fader('CROSSFADER',id==='decks'?16:43)+pair(btn('INVITE B2B','guestlist'),danger('LEAVE THE DECKS','endset')), '',hint('SONG 2 / 3')+hint('TURN CAP  4:32')+btn('CLOSE','decksclosed','tertiary act-close'),'wide'),'Closing keeps the decks. Holder notices replace the header tag, reopening the panel once. A and B preview a live mix. Beat strips, rotary marks and faders show a static position. In game the jog supports nudging and scrubbing. Choose Mixer for channel controls and Tracks to load.')
dj('decksclosed','Panel closed',()=>side(line(tag('ON SHIFT'),hint('HALL DJ'))+main('OPEN DECKS','decks')),'The DECKS control restores the panel without giving up the shift.')
dj('mixdesk','Mixer',()=>panel('HALL DECKS',deckNav('mixdesk')+channel(...['A','B'].map((d,i)=>stack(tag('DECK '+d)+['HIGH','MID','LOW','FILTER','FADER'].map((l,j)=>fader(l,[[55,48,47,50,86],[44,53,24,60,52]][i][j])).join('')+btn('HEADPHONE',i?'headphones':'headphonesa')))),fader('CROSSFADER',43),'IN MIX','wide'),'Faders are static illustrations. Drag or select and adjust with the directional pad in play.')
dj('headphonesa','Headphones A',()=>panel('HEADPHONE',fader('BALANCE',40)+fader('HEADPHONE LEVEL',62),back('mixdesk'),'DECK A'))
dj('headphones','Headphones',()=>panel('HEADPHONE',fader('BALANCE',40)+fader('HEADPHONE LEVEL',62),back('mixdesk'),'DECK B'))
dj('crate','Track list',()=>panel('HALL DECKS',deckNav('crate')+row('Afterhours Vibe','LOAD','loadtrack')+row('Smooth Horizon','PLAYED')+row('Serenity Bay','IN MIX'),back('decks'),'DECK B','wide'))
dj('loadtrack','Replace',()=>panel('DECK B',row('Afterhours Vibe','LOAD AGAIN TO REPLACE'),pair(btn('CANCEL','crate'),main('LOAD','syncdeck'))))
dj('syncdeck','Deck detail',()=>panel('DECK B',line(tag('Afterhours Vibe'),big('124 BPM'))+wave(8)+pair(btn('NUDGE -','syncdeck'),btn('NUDGE +','syncdeck'))+pair(btn('TEMPO -','syncdeck'),btn('TEMPO +','syncdeck')),back('decks'),'SYNC'))
dj('pauseda','Pause',()=>panel('DECK A',line(tag('Smooth Horizon'),big('1:48'))+wave(0),main('PLAY','decks'),'PAUSE'))
dj('cues','Cue pads',()=>panel('HOT CUE',wave(0)+grid(4,['1','2','3','4'].map(n=>btn(n,'decks'))),back('decks'),'DECK A'))
dj('cuesb','Cue pads / B',()=>panel('HOT CUE',wave(8)+grid(4,['1','2','3','4'].map(n=>btn(n,'decks'))),back('decks'),'DECK B'))
dj('cratea','Track list / A',()=>panel('HALL DECKS',deckNav('crate')+row('Afterhours Vibe','LOAD','loadtracka')+row('Smooth Horizon','ON AIR')+row('Serenity Bay','IN MIX'),back('decks'),'DECK A','wide'))
dj('loadtracka','Replace / A',()=>panel('DECK A',row('Afterhours Vibe','LOAD AGAIN TO REPLACE'),pair(btn('CANCEL','cratea'),main('LOAD','loadeda'))))
for(const [id,letter,name] of [['synca','A','Smooth Horizon'],['syncb','B','Serenity Bay'],['loadeda','A','Afterhours Vibe']]) dj(id,'Deck '+letter+' / '+name,()=>panel('DECK '+letter,line(tag(name),big('124 BPM'))+wave(8),back('decks'),'SYNC'))
dj('guestlist','B2B',()=>panel('INVITE B2B',tag('NO ONE ELSE IN THE HALL'),back('decks')))
dj('endset','Leave',()=>panel('HALL DECKS',tag('LEAVE THE DECKS?'),pair(btn('STAY','decks'),danger('LEAVE','leftearly'))))
dj('leftearly','Left early',()=>side(line(tag('LEFT EARLY'),hint('JOBS  12 MOON'))+main('REJOIN DJ LINE','queued')))
dj('setdone','Set complete',()=>side(line(tag('GREAT SET'),hint('CLEAN / SMOOTH'))+row('SHIFT',coin('25'))+row('JOBS',coin('12'))+main('REJOIN DJ LINE','queued')))
})()
