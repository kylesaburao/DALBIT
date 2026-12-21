;(() => {
const style=document.createElement('style')
style.textContent=`
#game #dTiles .d-tile{border:0;border-radius:0;border-bottom:1px solid var(--edge);background:transparent}
#game #dTiles .d-tile:hover{background:#ffffff0c}
#game:not(.compact) #dTiles.d-feature{grid-template-columns:260px 1fr;gap:8px 24px}
#game:not(.compact) #dTiles.d-feature .d-tile:first-child{grid-row:span 4;flex-direction:column;justify-content:center;align-items:center;text-align:center;border:0}
#game:not(.compact) #dTiles.d-feature .d-tile:first-child .item{font-size:20px}
#game:not(.compact) #dTiles.d-feature .d-tile:first-child .d-art{width:236px}
#game:not(.compact) #dTiles .d-tile{padding:8px 0;gap:16px}
#game:not(.compact) #dTiles .d-art{width:82px}
#game.compact #dTiles .d-tile{height:60px;padding:8px 0}
#game.compact #dTiles .d-copy{gap:4px}
#game.compact #dTiles{gap:8px 16px}

.d-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:8px}
.d-tile,.d-wrap{display:flex;align-items:center;text-align:left;gap:12px;padding:12px;border:1px solid var(--edge);border-radius:16px;background:#ffffff08;color:var(--led);white-space:normal;min-width:0}
.d-tile:hover,.d-tile:focus-visible{background:#ffffff16;border-color:var(--led)}
.d-art{width:92px;flex-shrink:0;display:block;filter:drop-shadow(0 5px 4px #0005)}
.d-hero{display:flex;align-items:center;gap:24px;padding:16px}
.d-hero>.d-art{width:42%;max-width:216px}
.d-copy{display:grid;gap:4px;line-height:1.4}
#game.compact .d-copy{line-height:16px}
.d-copy .item{font-weight:650}
.d-nav,.d-pair{display:flex;gap:8px}
.d-nav button,.d-pair>button{flex:1;white-space:nowrap}
.d-nav button{font:inherit;font-size:13px;font-weight:600;border:0;border-bottom:2px solid transparent;background:transparent;color:var(--dim);height:44px;padding:0 4px}
.d-nav button[aria-pressed=true],.d-nav button:hover{color:var(--led);border-color:currentColor}
.d-wrap{flex-direction:column;text-align:center;gap:8px}
.d-lock .d-art{filter:brightness(.1)}
.d-lock{color:var(--dim)}
.d-receipt{border:1px solid var(--edge);border-radius:16px;padding:16px}
.d-step button{width:44px;padding:0;justify-content:center}
.d-step output{min-width:24px;text-align:center}
.d-qty{color:var(--brass);font-weight:650}
#game.compact .d-tile{gap:8px;padding:8px;border-radius:12px}
#game.compact .d-tile .d-art{width:52px}
#game.compact .d-copy .item{font-size:13px}
#game.compact .d-hero{padding:0 8px;gap:16px}
#game.compact .d-hero>.d-art{width:124px}
#game.compact .d-nav button{font-size:12px;flex:auto}
#game.compact .d-receipt{padding:8px}
`
document.head.append(style)
// Original illustrations for this proposal. MenuData supplies names and glosses.
const repeat=(n,fn)=>Array.from({length:n},(_,i)=>fn(i)).join('')
const art=(k,variant=0)=>{
 const leaf='<path d="M29 59 Q-1 38 18 31 Q13 17 37 22 Q48 7 56 24 Q76 18 72 35 L56 60Z" fill="#509759"/><path d="M50 57 22 34 M48 49 38 25 M44 45 22 45 M50 48 62 29" stroke="#add870" stroke-width="3"/>'
 const meat=(k==='pork'||k==='wrap')?'#e5796b':k==='rib'?'#c04541':'#a84431'
 const cuts=repeat(k==='wrap'?2:4,i=>`<g transform="translate(${24+i*13} ${31+i*2}) rotate(-18)">
 <path fill="#712d29" d="M0 0 Q7 -4 18 0 L21 34 Q10 42 1 39Z"/>
 <path fill="${meat}" d="M0 0 Q7 -4 18 0 L20 31 Q10 38 1 35Z"/>
 <path fill="#ffd5ba" d="M1 0 Q6 11 4 20 L6 35 L2 35Z M8 -1 Q15 9 10 18 Q8 23 14 33 L11 34 Q5 23 9 15 Q12 9 6 -1Z M15 1 L18 0 L18 12Z"/></g>`)
 const glass=`<path fill="#bac9d7" d="M36 19 Q60 25 84 19 L79 79 Q60 86 41 79Z"/><path fill="${k==='tea'?'#d38b33':'#638bde'}" d="M39 26 H81 L77 74 Q61 81 43 74Z"/><ellipse cx="60" cy="25" rx="21" ry="6" fill="${k==='tea'?'#ffc968':'#b89eff'}"/><path fill="#fff7" d="M41 25 59 21 61 32 48 37Z M63 41 77 31 79 48 69 54Z M41 33 46 35 49 72 45 71Z"/><circle cx="78" cy="20" r="12" stroke="#ffe9a2" stroke-width="3" fill="#eca337"/>`
 const plate='<ellipse cx="60" cy="53" rx="56" ry="36" fill="#11191f"/><ellipse cx="60" cy="48" rx="55" ry="36" fill="#36454e" stroke="#d4b37c" stroke-width="2"/><ellipse cx="60" cy="48" rx="47" ry="29" fill="#1c282e" stroke="#59626a"/>'
 const garnish=repeat(10,i=>`<ellipse cx="${34+i*6}" cy="${45+(i*11%16)}" rx="2.5" ry="1.3" fill="#ffe0ad"/>`)+repeat(6,i=>`<ellipse cx="${51+i*5}" cy="${35+i*7%13}" rx="4" ry="2" stroke="#92ca55" stroke-width="2.5" fill="#487737"/>`)
 const bowl='<ellipse cx="60" cy="48" rx="46" ry="28" fill="#ad3522"/>'+repeat(12,i=>`<rect x="${27+i*17%58}" y="${31+i*11%27}" width="13" height="10" rx="2" fill="${['#ffb45c','#e4652d','#ffdfab'][i%3]}" transform="rotate(${i*31} 60 48)"/>`)
 const sweet=repeat(3,i=>`<ellipse cx="60" cy="${57-i*7}" rx="33" ry="19" stroke="#ab5623" stroke-width="4" fill="#eaa146"/>`)
 const ribeye='<path d="M26 33 Q59 8 89 33 C118 66 84 80 60 69 Q12 68 26 33Z" fill="#952c2b" stroke="#edb993" stroke-width="5"/><path d="M28 43 Q47 33 58 51 T89 39 M67 25 Q62 54 38 64 M48 46 51 29 M76 64 64 49 M32 50 44 53" stroke="#ffbc9e" stroke-width="3" fill="none"/><ellipse cx="73" cy="39" rx="10" ry="7" fill="#fcd5ac"/>'
 const galbi=repeat(3,i=>`<g transform="translate(${26+i*21} ${24+i*3}) rotate(12)"><rect width="21" height="44" rx="7" fill="#c55243" stroke="#78312a"/><path d="M2 5 19 15 M2 13 19 23 M17 3 3 23" stroke="#f89875" stroke-width="2"/><ellipse cx="10" cy="33" rx="7" ry="8" fill="#f9d9a7"/><ellipse cx="10" cy="33" rx="4" ry="5" fill="#cb8a70"/></g>`)
 const beef=repeat(15,i=>`<path d="M${30+i*19%57} ${30+i*11%32} q12 -9 17 2 t-9 7 t-12 -10" fill="${['#9f482c','#b46941','#813621'][i%3]}" stroke="#e19e64" stroke-width="1.5"/>`)
 const glaze=repeat(3,i=>`<g transform="translate(${22+i*4} ${35+i*15}) rotate(-12)"><rect width="62" height="17" rx="6" fill="#873c21" stroke="#532915"/><path d="M5 4 H54 M7 13 H48" stroke="#d48947" stroke-width="2"/><path d="M14 1 20 16 M26 1 32 16 M38 1 44 16" stroke-width="4" stroke="#532311"/><rect x="54" y="3" width="14" height="10" rx="4" fill="#f6c490"/></g>`)
 const filling=k==='wrap'?leaf+cuts+['<ellipse cx="68" cy="48" rx="12" ry="7" fill="#f9ddad"/>','<path d="M48 52l15 -21 24 13 -16 20z" fill="#ee632c"/>','','<path d="M46 34 Q55 54 93 33 Q76 71 46 34" fill="#8abe44"/>'][variant%4]:k==='rib'?leaf+glaze:k==='steak'?ribeye:k==='galbi'?leaf+galbi:k==='beef'?leaf+beef:k==='stew'?bowl:k==='cake'?sweet:leaf+cuts
 return `<svg class="d-art" aria-hidden="true" viewBox="0 0 120 96">${['tea','water'].includes(k)?glass:plate+filling+garnish}</svg>`
}
const dishes=[
 ['Samgyeopsal','Pork belly','pork'],['Hanwoo galbi','Korean beef short rib','galbi'],
 ['Bulgogi','Soy-marinated beef','beef'],['Hanwoo ribeye','Korean beef ribeye','steak'],
 ['Moonlight set','Pork and beef to share','rib'],['Pork set','Pork cuts for the table','pork'],
 ['Kimchi jjigae','Spicy kimchi stew','stew'],['Moonwater','Yuja soda, blue to violet','water'],
 ['Barley tea','Roasted barley tea','tea'],['Hotteok','Filled sweet pancake','cake'],
 ['Moonrise cut','Soy-pear glazed short rib','rib']
]
const cats={'Grill':[0,1,2,3,10],'Sets':[4,5],'Plates':[6],'Drinks':[7,8],'Desserts':[9],'Signature':[10,7]}
const copy=(a,b)=>`<div class="d-copy"><span class="item">${a}</span><span class="hint">${b}</span></div>`
const pair=(...html)=>`<div class="d-pair">${html.join('')}</div>`
const hero=([name,sub,k],extra='')=>`<div class="d-hero">${art(k)}<div class="stack">${copy(name,sub)}${extra}</div></div>`
const primary=(label,id)=>btn(label,id,'primary')
const cancel=(id='menu')=>btn('Cancel',id,'tertiary')
const table='Table 12'
const wide=(name,body,footer='')=>panel(name,body,footer,table,'wide')
const board=(id,label,view,note='')=>register(id,'Dining',label,view,note)
const fixed=(id,title,body,footer,label=title)=>board(id,label,()=>panel(title,body,footer))
const orderLine=(d,q,state)=>row(q+' × '+d[0],state)
const actions=pair(btn(icon('gift')+' Send','send'),btn(icon('people')+' Join','party'),btn('Orders','orders'),btn('Check','checkMeal'))
const placed=pair(btn('Menu','menu'),btn('Request grill','grillAsked'))
let selected=0, amount=1, destination=8, guest='Jin'

const basket=new Map()
const entries=()=>basket.size?[...basket]:[[selected,amount]]
const total=()=>entries().reduce((sum,[,n])=>sum+n,0)
const orderRows=()=>entries().map(([i,q])=>orderLine(dishes[i],q,[7,8].includes(i)?'Pouring':i===6?'Cooking':'Preparing')).join('')
document.addEventListener('click',e=>{
 const b=e.target.closest('[data-go]')
 if(!b)return
 const source=b.closest('#game')?.dataset.state
 if(source==='dish'&&!b.closest('.nav-path')&&b.dataset.go==='basket'&&!b.dataset.remove)basket.set(selected,amount)
 if(source==='basket'&&b.dataset.go==='dish'){
   selected=Number(b.dataset.index)
   amount=basket.get(selected)||amount
 }
 if(source==='dish'&&b.dataset.remove)basket.delete(selected)
 if(['orders','grillAsked'].includes(source)&&b.dataset.go==='menu')basket.clear()
},true)
function tiles(cat,gift){
 return cats[cat].map(i=>`<button class="d-tile" data-pick="${i}" data-gift="${gift}">${art(dishes[i][2])}${copy(dishes[i][0],({1:'Beef short rib',4:'Pork and beef',5:'Pork to share',7:'Yuja soda',9:'Sweet pancake',10:'Glazed short rib'})[i]||dishes[i][1])}</button>`).join('')
}
const browse=gift=>wide(gift?'Send a dish':'Menu',
 `<div class="d-nav">${Object.keys(cats).map((cat,i)=>`<button aria-pressed="${i===0}" data-cat="${cat}" data-gift="${gift}">${cat}</button>`).join('')}</div>
 <div class="d-grid d-feature" id="dTiles">${tiles('Grill',gift)}</div>`,gift?cancel():basket.size?primary('Review order ('+total()+')','basket'):actions)
board('menu','Menu',()=>browse(false),'Grill table sample. Choose a dish to set its quantity. Category samples reflect unlocked items at this table.')
board('send','Send a dish',()=>browse(true),'Pick one dish and an occupied table. Gifts do not use an open order slot.')
document.addEventListener('click',e=>{
 const b=e.target.closest('[data-cat],[data-pick],[data-step],[data-dest],[data-guest]')
 if(!b)return
 const {cat,pick,gift,step,dest,guest:name}=b.dataset
 if(cat){
   b.parentNode.querySelectorAll('button').forEach(x=>x.setAttribute('aria-pressed',x===b))
   document.getElementById('dTiles').classList.toggle('d-feature',cat==='Grill')
   document.getElementById('dTiles').innerHTML=tiles(cat,gift==='true')
 }else if(pick!==undefined){
   selected=+pick;amount=basket.get(selected)||1;go(gift==='true'?'sendTable':'dish')
 }else if(step){
   amount=Math.min(10,Math.max(1,amount+Number(step)))
   document.getElementById('dCount').value=amount
   document.querySelectorAll('[data-step]').forEach(x=>x.disabled=amount===1&&+x.dataset.step<0||amount===10&&+x.dataset.step>0)
 }else if(dest){destination=dest;go('sendConfirm')}
 else if(name){guest=name;go('inviteConfirm')}
})
board('dish','Dish detail',()=>wide('Choose quantity',hero(dishes[selected],
 `<div class="line d-step"><button class="d-tile" aria-label="Decrease" data-step="-1" ${amount===1?'disabled':''}>${icon('minus')}</button><output id="dCount">${amount}</output><button class="d-tile" aria-label="Increase" data-step="1" ${amount===10?'disabled':''}>${icon('plus')}</button><span class="hint">Max 10</span></div>`),
 pair(btn('Back','menu'),basket.has(selected)?btn('Remove',basket.size>1?'basket':'menu','danger').replace('data-go','data-remove="yes" data-go'):'',primary('Review order','basket'))))

const review=()=>entries().map(([i,n])=>row(n+' × '+dishes[i][0],'Edit','dish').replace('data-go','data-index="'+i+'" data-go')).join('')+
 `<div class="spread hint"><span>You ${total()} / 24</span><span>Table ${total()} / 48</span></div>`
board('basket','Review order',()=>wide('Your order',review(),pair(btn('Add dishes','menu'),
  total()>24||entries().length>8?btn(total()>24?'Over 24 items':'Over 8 dishes','','disabled'):primary('Order '+total()+(total()===1?' item':' items'),'orders'))),
 'Two diners. Open counts include the basket. Add dishes to compare a mixed order. Edit a line to remove it.')
board('mixedOrder','Mixed order',()=>wide('Your orders',orderLine(dishes[0],2,'Preparing')+orderLine(dishes[6],1,'Cooking')+orderLine(dishes[7],2,'Pouring'),btn('Menu','menu')))
board('orderPending','Sending order',()=>wide('Your order',orderLine(dishes[selected],amount,'Sending'),btn('Sending…','','disabled')))
board('orderError','Order refused',()=>wide('Kitchen closed',orderLine(dishes[selected],amount,'Not sent')+'<span class="item">Your basket is saved</span>',pair(btn('Menu','menu'),primary('Review order','basket'))))
board('orderFull','At capacity',()=>wide('Your share is full',row('You','24 / 24')+row('Table','28 / 48'),pair(btn('Your orders','orders'),btn('Order','','disabled'))))
board('orders','Your orders',()=>wide('Your orders',orderRows(),entries().some(([i])=>[0,1,2,3,4,5,10].includes(i))?placed:btn('Menu','menu')))
board('grillAsked','Grill requested',()=>wide('Your orders',orderRows(),pair(btn('Menu','menu'),btn('Grill requested','','disabled'))))
fixed('ordersEmpty','Your orders','<span class="item">No open orders</span>',pair(btn('Menu','menu'),btn('Order meat first','','disabled')),'No orders')
fixed('loadingMenu','Menu','<span class="item">Loading menu…</span>',btn('Order','','disabled'),'Menu loading')
fixed('checkMeal','Check',row(table,'0 WON'),pair(cancel(),primary('Request check','mealDone')))
fixed('mealDone','Thank you',row('Total','0 WON'),btn('Meal summary','mealSummary'),'Check received')
const summary=row('Dishes','6')+row('Perfect','4')+row('Samgyeopsal ssam','New')+row('Toasts','2')+row('Table bond','1')+row('Spills','0')
fixed('mealSummary','Meal summary',summary,btn('Menu','menu'))
board('sendTable','Choose a table',()=>wide('Send '+dishes[selected][0]+' to',
 [[8,3],[15,2],[16,4]].map(([n,p])=>`<button class="d-tile spread" data-dest="${n}">${copy('Table '+n,p+' seated')}${icon('right')}</button>`).join(''),cancel('send')))
board('sendConfirm','Confirm gift',()=>wide('Send to table '+destination+'?',hero(dishes[selected]),pair(cancel('sendTable'),primary('Send gift','dishSent'))))
board('dishSent','Gift sent',()=>wide('Gift sent',row(dishes[selected][0],'To table '+destination),btn('Menu','menu')))
fixed('sendError','Gift refused','<span class="item">Nobody seated there</span>',pair(cancel(),primary('Choose table','sendTable')))
fixed('sendEmpty','Send a dish','<span class="item">No other tables seated</span>',cancel(),'No recipients')
fixed('party','Invite to your table','<div class="d-grid">'+['Jin','Mina','Ari','Sora','Bora','Eun'].map(n=>`<button class="d-tile" data-guest="${n}">${icon('people')}${n}</button>`).join('')+'</div>',cancel())
board('inviteConfirm','Confirm invite',()=>panel('Invite '+guest+'?',row('Your table','12'),pair(cancel('party'),primary('Send invite','inviteSent'))))
board('inviteSent','Invite sent',()=>panel('Invite sent',row(guest,table),btn('Menu','menu')))
fixed('partyEmpty','Invite to your table','<span class="item">No one else here</span>',cancel(),'Party empty')
fixed('partyInvite','Table invitation','<span class="item">Mina invites you to table 8</span>',pair(btn('Not now','menu','tertiary'),primary('Join','yourSeat')))

const marker=(id,title)=>board(id,title,()=>`<div class="stack" style="position:absolute;top:40%;left:50%;transform:translateX(-50%);align-items:center;color:var(--brass)"><div class="glass line item" style="padding:12px;border:2px solid currentColor;border-radius:16px">${icon('food')}${title}</div>${icon('down',32)}</div>`,'World marker above the held seat or table.')
marker('yourSeat','Your seat')
marker('yourTable','Your table')
fixed('switchSeat','Switch to seat 4?',row('Current seat','2'),pair(btn('Keep seat 2','menu'),primary('Switch','yourSeat')))
fixed('joinSeat','Join table 8, seat 2?',row('Current seat','Table 12, seat 4'),pair(btn('Keep seat 4','menu'),primary('Join','yourSeat')))

function rooms(own){
 return row('Room 1','Booked')+row('Room 2',own?'Booked | You':'Free')+row('Soban room','Booked')
}
fixed('desk','Private rooms',rooms(false),primary('Book room 2','deskOwn'))
fixed('deskOwn','Private rooms',rooms(true),btn('Release room 2','releaseRoom','danger'),'Room booked')
fixed('releaseRoom','Release room 2?',row('Room 2','Booked | You'),pair(cancel('deskOwn'),btn('Release','desk','danger')))
const tablet=(id,label,content)=>board(id,label,()=>`<div class="glass stack" style="position:absolute;width:344px;padding:20px;left:50%;top:54%;transform:translate(-50%,-50%);border:2px solid var(--brass);border-radius:20px;text-align:center;gap:16px"><div class="spread label"><span>MOONLIGHT</span><span>Table 12</span></div>${content}</div>`,'Table tablet face shown straight on for inspection.')
tablet('tablet','Tablet',`<div>${icon('food',40)}</div>`+primary('Menu','menu')+'<span class="hint">Tap to order</span>')
tablet('tabletComing','Tablet delivery',`<div>${icon('clock',40)}</div>`+copy('Order on its way','2 × Samgyeopsal'))
tablet('tabletThanks','Tablet check',copy('Thank you','0 WON'))
tablet('tabletSummary','Tablet summary','<span class="item">Meal summary</span>'+row('Spills','0')+row('Moon earned','12'))
const classics=['Samgyeopsal ssam','Kimchi samgyeopsal','','The classic trio']
fixed('wraps','Wrap book',row('Classics','3 of 20')+'<div class="d-grid">'+repeat(20,i=>`<div class="d-wrap label ${classics[i]?'':'d-lock'}">${art('wrap',i)}${classics[i]||'Locked'}</div>`)+'</div>',btn('Back','moon'))
})()
