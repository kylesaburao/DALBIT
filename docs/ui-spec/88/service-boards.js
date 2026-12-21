// Offline fixtures for the carried tools, bartender and deck controls.
// Values mirror Kit.Food.Tools, Kit.Food.Eat, WorkConfig.Bar and MixConfig.Grid.
;(() => {
const stack = html => '<div class="stack">'+html+'</div>'
const grid = (n,html) => '<div class="svc-grid" style="--n:'+n+'">'+html+'</div>'
const status = (l,r) => '<div class="spread"><span class="hint">'+l+'</span><span class="value">'+r+'</span></div>'
const custom = (label,action,css='',attrs='') => '<button class="btn '+css+'" data-service="'+action+'" '+attrs+'>'+label+'</button>'
const compact = () => game.classList.contains('compact')
const touch = () => compact() || game.clientWidth===1024
const code = (id,group,label,draw,note,rail=false) => {
 register(id,group,label,draw,note,rail)
 if(query.get('study')!=='0')studyBoards.add(id)
}

// Hotbar. One tool per slot, spent segments run clockwise from the top.
const pictures = {
 beer:'<path d="M35 16h6q12 0 5 18H36" stroke="#adbec8" stroke-width="3" fill="none"/><path d="M11 10h27l-2 35H13Z" fill="#758393"/><path d="M14 12h21v30H15Z" fill="#181e26"/><path d="M15 21h19v20H16Z" fill="#e9a640"/><path d="M15 21h19" stroke="#fff1cc" stroke-width="6"/><path d="M19 25v12" stroke="#fff0bd" stroke-width="2"/>',
 cup:'<path d="M10 9h32l-4 36H14Z" fill="#b8c8d2" fill-opacity=".24" stroke="#deebf2" stroke-width="2"/><ellipse cx="26" cy="9" rx="16" ry="4" fill="#8798a3" stroke="#c9d7df"/><path d="M17 17l2 20h13" stroke="#deebf2" fill="none" stroke-width="2"/>',
 rice:'<ellipse cx="26" cy="26" rx="22" ry="15" fill="#968168"/><ellipse cx="26" cy="24" rx="21" ry="12" fill="#302f30"/><ellipse cx="26" cy="22" rx="17" ry="10" fill="#e3d8c3"/><path d="M11 23Q20 5 37 18L32 25Z" fill="#faf1de"/><path d="M12 34Q26 43 42 34" fill="none" stroke="#cab98e" stroke-width="2"/>',
 wrap:'<path d="M9 39Q-3 22 8 17Q10 4 23 12Q36 0 40 15Q56 19 43 35L27 45Z" fill="#759e54"/><path d="M9 38L37 12M16 14L20 28L37 26" stroke="#b7cd72" stroke-width="2" fill="none"/><ellipse cx="25" cy="25" rx="12" ry="9" fill="#f4e8d4"/><path d="M17 19L33 15L37 29L21 32Z" fill="#ba5737"/><path d="M19 23L33 19M21 27L35 23" stroke="#743520" stroke-width="2"/>',
 glow:'<path d="M14 38l6-29M31 39l8-28" stroke="#c0adff" stroke-width="6" stroke-linecap="round"/><path d="M14 38l1-6M31 39l2-6" stroke="#615087" stroke-width="8"/>',
 shaker:'<path d="M19 5h14v7H19ZM11 20l8-7h14l8 7-6 27H17Z" fill="#b4bac5"/><path d="M24 14L19 21L22 44H28V14" fill="#f4f4ee"/><path d="M12 22H40" stroke="#474c57" stroke-width="2"/>'
}
const things=[
 ['Beer','beer',3,2],['Ssam','wrap',3,3],['Water','cup',2,0],['Rice','rice',5,4],
 ['Glowsticks','glow',1,1],['Shaker','shaker',1,1]
]
const fullList=[0,1,2,3,1,0,3,2,1,0,4,5]
function slot(type,i,selected){
 const [name,art,total,left]=things[type]
 const step=100/total,gap=total===1?0:2
 const segments=Array.from({length:total},(_,j)=>`<path pathLength="100" stroke-dasharray="${step-gap} ${100-step+gap}" stroke-dashoffset="${-(j*step+gap/2)}" stroke-opacity="${j<total-left?.2:selected?1:.4}" d="M27 1H41Q53 1 53 13V41Q53 53 41 53H13Q1 53 1 41V13Q1 1 13 1Z"/>`).join('')
 return `<button class="carry-slot ${art}" aria-label="${name}${total>1?', '+left+' of '+total+' left':''}" aria-pressed="${selected}" data-type="${type}" draggable="${!touch()}">
 <svg class="carry-ring" aria-hidden="true" viewBox="0 0 54 54" fill="none" stroke="currentColor" stroke-width="2">${segments}</svg>
 ${!touch()&&i<10?'<span class="carry-key">'+((i+1)%10)+'</span>':''}
 <svg class="carry-art" aria-hidden="true" viewBox="0 0 52 52">${pictures[art]}</svg>${!left?'<span class="carry-empty">Empty</span>':''}</button>`
}
const tipsy = () => `<div class="drink-meter ${touch()?'touch':''}" role="img" aria-label="Tipsy, level one of four">
 <svg width="40" height="40" viewBox="0 0 40 40" stroke="currentColor" stroke-width="2" fill="none"><circle cx="20" cy="20" r="18" stroke-dasharray="48 114" transform="rotate(-90 20 20)"/><path d="M12 13H28L20 22Z M20 22V29M15 29H25M15 16H25"/></svg>
 <div>${[1,2,3,4].map(()=>'<i></i>').join('')}</div></div>`
function bar(items,selected,full=false){
 requestAnimationFrame(()=>{
  const track=scene.querySelector('.carry-track')
  if(!track)return
  const wrap=track.parentElement
  const pitch=track.children[1].offsetLeft-track.children[0].offsetLeft
  const gap=pitch-track.children[0].offsetWidth
  wrap.style.width=(Math.floor((wrap.offsetWidth+gap)/pitch)*pitch-gap)+'px'
  const active=track.querySelector('[aria-pressed=true]')
  if(active&&!full)showName(active,true)
 })
 return tipsy()+`<div class="carry ${touch()?'touch':''}"><div class="carry-track">${items.map((t,i)=>slot(t,i,i===selected)).join('')}</div><div class="carry-name glass" role="status" ${full?'data-full':''} ${!full&&selected<0?'hidden':''}>${full?'Hands full':selected>=0?things[items[selected]][0]:''}</div></div>`
}
const brief='Select or put away by slot or number. Keyboard only shows 1–0. The ring counts remaining bites or sips. The name appears for two seconds after switching. Static art stands in for the live carried model.'
code('hotbar','Hotbar','In hand',()=>bar([0,1,2,3,4,5],0),brief,true)
code('hotbarRest','Hotbar','Stowed',()=>bar([0,1,2,3],-1),brief,true)
code('hotbarOverflow','Hotbar','Overflow and gear',()=>bar(fullList,3),'Ten food and drink tools plus gear. Drag to swap. Touch drags scroll when the row overflows. The ring around the glass above the stick is the separate tipsy meter.',true)
code('handsFull','Hotbar','Hands full',()=>bar(fullList,1,true),'A refused pickup replaces the name for two seconds. The refusal snapshot here stays visible until a selection.',true)
code('hotbarPhoto','Photo','Inventory hidden',()=>states.photo.render(),'Photo mode suppresses carried tools and the tipsy meter. Carry state is retained.')
code('hotbarDecks','DJ','Inventory hidden',()=>states.decks.render(),'Opening the DJ panel suppresses the bar. Restore after closing unless photo mode or lack of room still hides it.')
function showName(el,transient=false){
 const wrap=el.closest('.carry'),pill=wrap.querySelector('.carry-name')
 if(pill.hasAttribute('data-full')&&!transient)return
 clearTimeout(pill.expire);pill.expire=null
 pill.removeAttribute('data-full')
 pill.hidden=false
 pill.textContent=things[el.dataset.type][0]
 const x=el.offsetLeft-el.parentElement.scrollLeft+el.offsetWidth/2
 pill.style.left=Math.max(pill.offsetWidth/2,Math.min(wrap.clientWidth-pill.offsetWidth/2,x))+'px'
 if(transient)pill.expire=setTimeout(()=>{pill.hidden=true;pill.expire=null},2000)
}
let dragged=null,finger=null
function swap(a,b){
 if(!a||!b||a===b||!a.isConnected)return
 const cells=[...a.parentElement.children],i=cells.indexOf(a),j=cells.indexOf(b)
 if(j<0)return
 const first=slot(+b.dataset.type,i,b.getAttribute('aria-pressed')==='true')
 b.outerHTML=slot(+a.dataset.type,j,a.getAttribute('aria-pressed')==='true')
 a.outerHTML=first
 scene.querySelector('.carry-name').hidden=true
}
scene.addEventListener('dragstart',e=>{
 dragged=e.target.closest('.carry-slot')
 if(dragged)e.dataTransfer.setData('text/plain',dragged.dataset.type)
})
scene.addEventListener('dragover',e=>{if(dragged)e.preventDefault()})
scene.addEventListener('drop',e=>{if(dragged){e.preventDefault();swap(dragged,e.target.closest('.carry-slot'))}})
scene.addEventListener('dragend',()=>dragged=null)
scene.addEventListener('touchstart',e=>{
 const el=e.target.closest('.carry-slot')
 finger=el&&el.parentElement.scrollWidth<=el.parentElement.clientWidth?el:null
},{passive:true})
scene.addEventListener('touchend',e=>{
 if(!finger)return
 const t=e.changedTouches[0],end=document.elementFromPoint(t.clientX,t.clientY)?.closest('.carry-slot')
 if(end&&end!==finger){e.preventDefault();swap(finger,end)}
 finger=null
})
scene.addEventListener('pointerover',e=>{
 const el=e.target.closest('.carry-slot')
 if(el&&e.pointerType==='mouse')showName(el)
})
scene.addEventListener('pointerout',e=>{
 const el=e.target.closest('.carry-slot')
 if(!el||el.contains(e.relatedTarget)||e.pointerType!=='mouse')return
 const pill=el.closest('.carry').querySelector('.carry-name')
 if(!pill.hasAttribute('data-full')&&!pill.expire)pill.hidden=true
})
scene.addEventListener('click',e=>{
 const el=e.target.closest('.carry-slot')
 if(!el)return
 const track=el.parentElement,index=[...track.children].indexOf(el)
 const equip=el.getAttribute('aria-pressed')!=='true'
 for(const button of track.querySelectorAll('[aria-pressed=true]')){
  const i=[...track.children].indexOf(button)
  if(button!==el)button.outerHTML=slot(+button.dataset.type,i,false)
 }
 el.outerHTML=slot(+el.dataset.type,index,equip)
 const fresh=track.children[index]
 fresh.focus({preventScroll:true})
 if(equip)showName(fresh,true)
 else fresh.closest('.carry').querySelector('.carry-name').hidden=true
})
document.addEventListener('keydown',e=>{
 if(touch()||e.target.closest('input,textarea,select,[contenteditable]')||e.repeat||!/^\d$/.test(e.key))return
 scene.querySelectorAll('.carry-slot')[(Number(e.key)+9)%10]?.click()
})

// WorkConfig.Bar orders the back bar and limits the current mix to six taps.
const ingredients=['Soju','Beer','Makgeolli','Bourbon','Gin','Dark rum','Campari','Walnut liqueur','Champagne','Soda','Citrus','Grapefruit','Yuja','Omija','Pear','Butterfly pea','Honey','Black sugar','Jujube','Black sesame','Cream','Charcoal','Barley tea','Ice','Garnish','Stack']
const methods=['Shake','Stir','Pour']
const recipe=['Soju','Yuja','Honey','Soda']
const maxTaps=6
function tapTray(taps){
 return (taps.length?'<div class="svc-taps">'+taps.map(name=>custom(name,'undo')).join('')+'</div>':'<div class="svc-empty hint">Tap the back bar</div>')+
 grid(3,methods.map(word=>taps.length?custom(word,'finish'):btn(word,'','disabled')).join(''))
}
function bartender(free,taps){
 requestAnimationFrame(()=>{
  const body=scene.querySelector('.svc-bar .body')
  if(!body||body.scrollHeight<=body.clientHeight)return
  const rows=body.querySelectorAll('[data-tap]')
  const bottom=body.offsetTop+body.clientHeight
  const last=[...rows].reverse().find(el=>el.offsetTop+el.offsetHeight<=bottom)
  if(last)body.style.maxHeight=(last.offsetTop+last.offsetHeight-body.offsetTop)+'px'
 })
 const hint=free?'':'<div class="svc-recipe"><span>'+recipe.join(' / ')+'</span><span>Stir</span></div>'
 const shelf=grid(4,ingredients.map((name,i)=>custom(name,'tap','',`data-tap="${i}" ${taps.length===maxTaps?'disabled':''}`)).join(''))
 const title=free?'Free mix':'Full moon'
 return panel(compact()?'<span class="stack svc-title">'+title+hint+'</span>':title,(compact()?'':hint)+shelf,'<div class="svc-tray stack">'+tapTray(taps)+'</div>',btn('Close','barclosed','tertiary'),'wide svc-bar')
}
for(const [id,label,free,taps] of [
 ['barjob','Ordered drink',false,[]],['barrecipe','Recipe in progress',false,recipe.slice(0,2)],
 ['barfree','Free mix',true,[]],['barfull','All six taps',true,['Gin','Yuja','Grapefruit','Honey','Ice','Garnish']]
])code(id,'Bar',label,()=>bartender(free,taps),'Choose up to six taps. Press any selected ingredient to remove the last. Any method submits the current combination and clears the tray. The recipe is a hint. The offline preview sends nothing.')
code('barclosed','Bar','Mixer closed',()=>'<div class="glass stack act-side">'+status('On shift','Glass bar')+btn('Clock out','clockout','danger')+'</div>','Close dismisses the mixer without ending the shift. Use the station prompt to reopen in play.')
scene.addEventListener('click',event=>{
 const el=event.target.closest('.svc-bar [data-service]')
 if(!el)return
 const wrap=el.closest('.svc-bar'), tray=wrap.querySelector('.svc-tray')
 const taps=Array.from(tray.querySelectorAll('[data-service=undo]'),b=>b.textContent)
 if(el.dataset.service==='tap'&&taps.length<maxTaps)taps.push(ingredients[+el.dataset.tap])
 if(el.dataset.service==='undo')taps.pop()
 if(el.dataset.service==='finish')taps.length=0
 tray.innerHTML=tapTray(taps)
 wrap.querySelectorAll('[data-tap]').forEach(b=>b.disabled=taps.length===maxTaps)
})

// The deck face and the page use the same size and quantization per deck.
if(query.get('study')!=='0')studyBoards.add('playingb')
const sizes=[1,2,4,8,16],brakes=[.5,1,2,4]
const defaults=()=>({size:4,quantize:true,key:true,loop:0,brake:1,position:0})
const decks={A:defaults(),B:defaults()}
const cycle=(list,value)=>list[(list.indexOf(value)+1)%list.length]
const control=(word,action,off=false)=>custom(word,action,off?'disabled':'',off?'disabled':'')
function toolPage(deck,mode){
 const empty=mode==='empty',d=mode==='live'?decks[deck]:defaults()
 if(mode==='loop')d.loop=4
 if(mode==='manual')Object.assign(d,{size:8,quantize:false})
 const speed=deck==='A'?124:122
 const start=-(deck==='A'?108:6)*speed/60
 if(mode==='start')d.position=start
 const jump=(reverse)=>control(icon(reverse?'left':'right')+'<span class="svc-sr">Jump '+(reverse?'back':'forward')+'</span>',reverse?'prev':'next',empty||reverse&&d.position<=start)
 const flip=(word,action,on)=>custom((on?icon('check',16):'')+word,action,empty?'disabled':on?'svc-on':'',empty?'disabled':'aria-pressed="'+on+'"')
 const position=(deck==='A'?108:6)+d.position*60/speed
 const at=mode==='start'?0:Math.max(position,0)
 const stamp=Math.floor(at/60)+':'+String(Math.floor(at%60)).padStart(2,'0')
 const info=status(empty?'No track':deck==='A'?'Smooth Horizon':'Serenity Bay',empty?'':stamp+' / '+speed+' BPM')
 const jumps='<div class="svc-jumps">'+jump(true)+control('Size '+d.size,'size',empty)+jump(false)+control('Halve','halve',!d.loop||d.loop<=.25)+control('Double','double',!d.loop||d.loop>=32)+'</div>'
 const loops=grid(3,flip('Loop '+d.size,'loop',d.loop>0)+flip('Quantize','quantize',d.quantize&&!empty)+flip('Key','key',d.key&&!empty))
 const other=grid(4,control('Brake '+(d.brake===.5?'1/2':d.brake)+(d.brake>1?' beats':' beat'),'brake',empty)+btn('Cue',deck==='A'?'cues':'cuesb',empty?'disabled':'secondary')+btn('Sync',deck==='A'?'synca':'syncb',empty?'disabled':'secondary')+btn('Load',deck==='A'?'cratea':'crate'))
 return panel('Tools',info+jumps+loops+other,btn('Back','decks','tertiary'),'Deck '+deck+(d.loop?' / '+d.loop+' beats':''),'wide svc-tools')
}
for(const [id,deck,mode] of [['toolsA','A','live'],['toolsB','B','live'],['toolsLoop','A','loop'],['toolsManual','B','manual'],['toolsStart','B','start'],['toolsEmpty','B','empty']]){
 code(id,'DJ','Tools / '+deck+' / '+mode,()=>toolPage(deck,mode),'Jump and Loop share Size. Quantize and Key start on. Each deck keeps its own controls. The preview uses a fixed beat grid and silent transport. The header returns to the decks.')
}
scene.addEventListener('click',event=>{
 const el=event.target.closest('.svc-tools [data-service]')
 if(!el)return
 const id=game.dataset.state,deck=['toolsA','toolsLoop'].includes(id)?'A':'B',d=decks[deck]
 if(id==='toolsLoop')Object.assign(d,defaults(),{loop:4})
 if(id==='toolsManual')Object.assign(d,defaults(),{quantize:false,size:8})
 if(id==='toolsStart')Object.assign(d,defaults(),{position:-6*122/60})
 const key=el.dataset.service
 if(key==='prev'||key==='next')d.position+=key==='prev'?-d.size:d.size
 d.position=Math.max(d.position,-(deck==='A'?108*124:6*122)/60)
 if(key==='size')d.size=cycle(sizes,d.size)
 if(key==='brake')d.brake=cycle(brakes,d.brake)
 if(key==='quantize'||key==='key')d[key]=!d[key]
 if(key==='loop')d.loop=d.loop?0:d.size
 if(key==='double')d.loop*=2
 if(key==='halve')d.loop/=2
 go('tools'+deck)
 scene.querySelector('[data-service="'+key+'"]')?.focus({preventScroll:true})
})
})()
