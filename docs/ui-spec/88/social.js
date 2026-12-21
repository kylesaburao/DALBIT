// Offline artboards. Sample inventory, identities and balances only.
// Product names and terms follow Catalogue, KitStore and KitMoonPanel.
(() => {
  const styles = document.createElement('style')
  styles.textContent = `
    .soc-grid {display:grid;grid-template-columns:repeat(var(--cols),minmax(0,1fr));gap:8px}
    .soc-grid > * {min-width:0}
    #game .soc-grid button.btn {padding:0 8px;width:100%;font-size:12px}
    .soc-tile {display:flex;align-items:center;text-align:left;gap:12px;padding:12px;
      background:#ffffff08;border:1px solid var(--edge);border-radius:12px;color:var(--led);
      min-height:48px;font:inherit;cursor:pointer}
    #game .soc-tile {border:1px solid var(--edge);padding:12px;background:#ffffff08}
    #game .soc-tile:hover {background:#ffffff18;border-color:var(--dim)}
    #game .soc-tile .item {line-height:1.3}
    #game .soc-dance input {background:transparent;appearance:auto}
    #game .soc-photo .line button {width:auto}
    .soc-tile:hover {background:#ffffff14;border-color:var(--dim)}
    .soc-tile:active {background:#ffffff24}
    .soc-art {display:block;flex:none;width:72px;height:60px}
    .soc-info {display:flex;flex-direction:column;gap:4px;flex:1;min-width:0}
    .soc-info>* {white-space:normal;overflow-wrap:anywhere}
    .soc-brand {background:#222a32;border-radius:10px;display:grid;place-items:center;min-height:112px}
    .soc-brand .soc-art {width:100%;height:160px}
    .compact .soc-brand .soc-art {height:104px}
    .soc-deck {grid-template-columns:repeat(2,minmax(0,1fr))}
    .soc-home {display:grid;grid-template-columns:45fr 55fr;gap:20px}
    .soc-night {position:relative;display:flex;flex-direction:column;justify-content:space-between;background:#263848;border-radius:14px;overflow:hidden}
    .soc-night>svg {position:absolute;inset:auto 0 90px;height:118px}
    .soc-wallet {position:relative;padding:20px;font-size:32px;font-weight:600;letter-spacing:0}
    .soc-wallet small {font-size:13px;font-weight:500}
    #game .soc-mission {display:grid;position:relative;gap:8px;background:#172732;padding:16px;text-align:left}
    .soc-progress {height:3px;border-radius:3px;background:#ffffff28}
    .soc-progress:before {display:block;content:"";height:100%;width:33.33%;background:#edce95;border-radius:3px}
    .soc-links {display:grid;grid-template-columns:1fr 1fr;gap:8px}
    #game .soc-links button {height:64px;padding:0 12px;gap:12px;font-size:14px;border-radius:8px;background:#ffffff06}
    #game .soc-links button:first-child {color:#15171b;background:var(--led)}
    #game .soc-links button:first-child:focus-visible {outline-color:black}
    #game.compact .soc-links button {height:44px;padding:0 8px;gap:8px;font-size:12px}
    .compact .soc-home {gap:12px}
    .compact .soc-wallet {padding:12px;font-size:24px}
    .compact .soc-night>svg {bottom:74px;height:84px}
    #game.compact .soc-mission {padding:10px 12px}
    .soc-amount {color:#e1c18d;font-variant-numeric:tabular-nums}
    .soc-strip {padding:8px 12px;background:#ffffff0a;border-radius:10px}
    .soc-dance {accent-color:#ccbaff}
    .soc-dance input {width:100%;margin:0;min-width:60px;height:44px;cursor:pointer}
    .soc-dance output {min-width:52px;color:#dfd3ff;text-align:right}
    .soc-dance .label {min-width:56px}
    .soc-pose {width:24px;height:28px;flex:none}
    #game .soc-stock .soc-tile {padding:8px;gap:8px;height:100px}
    #game.compact .soc-stock .soc-tile {height:76px}
    #game.compact .soc-stock .soc-art {width:56px;height:48px}
    #game.compact .soc-stock .item {font-size:13px}
    #game .soc-stock .soc-tile {align-items:center}
    #game .soc-stock .soc-info {gap:3px}
    #game .dance-sheet .tabs .selected {background:#d6c2ff}
    #game .dance-sheet .head {color:#d6c2ff}
    #game .dance-sheet .btn.secondary {box-shadow:inset 0 0 0 1px #baa0ed99}
    #game .soc-stamp {pointer-events:none}
    .soc-photo {position:absolute;top:72px;left:50%;transform:translateX(-50%);padding:12px;max-width:calc(100% - 100px);width:600px}
    .compact .soc-photo {top:64px;padding:8px;width:536px}
    #game .soc-photo .line button {padding:0 8px;min-width:44px}
    .soc-photo .line {justify-content:center}
    .soc-photo .soc-read {min-width:28px;text-align:center}
    .soc-photo .hint {text-align:center}
    .soc-touch {position:absolute;bottom:32px;right:60px;padding:8px;display:none}
    .compact .soc-touch {display:flex}
    .compact .soc-keys, #game:not(.compact) .soc-taps {display:none}
    .soc-frame {position:absolute;inset:12px;border:2px solid white;border-radius:20px;pointer-events:none}
    .soc-cover {position:absolute;inset:0;pointer-events:none;backdrop-filter:grayscale(1)}
    .soc-stamp {position:absolute;right:56px;bottom:32px;color:white;background:#111820dd;padding:8px 12px;border-radius:8px;text-align:center;letter-spacing:3px;font-size:14px}
  `
  document.head.append(styles)
  const grid = (cols, content) => `<div class="soc-grid" style="--cols:${cols}">${content}</div>`
  const info = (item, label) => `<span class="soc-info"><span class="item">${item}</span><span class="hint">${label}</span></span>`
  const tile = (id, content) => `<button class="soc-tile" data-go="${id}">${content}</button>`
  const amount = n => `<span class="soc-amount">${n} MOON</span>`
  const back = (id='moon') => btn(icon('back')+' Back',id,'tertiary')
  const pair = (first,second) => grid(2,first+second)
  const bind = (id,label,draw,note='') => register(id,'Moon',label,draw,note)
  const glass = (name,body) => `<div class="glass stack ${name}">${body}</div>`
  const nav = [['Shop','shop','cart'],['Owned','owned','check'],['Album','album','star'],
    ['Goals','goals','heart'],['Stats','stats','people'],['Events','events','clock'],
    ['Wraps','wraps','food'],['VIP','vip','moon'],['Store','store','gift']]
  const night = `<svg viewBox="0 0 280 100" width="100%" height="100%" preserveAspectRatio="xMidYMax slice" aria-hidden="true">
    <circle cx="208" cy="55" r="41" fill="#edce95"/>
    <circle cx="208" cy="55" r="47" fill="none" stroke="#edce95" opacity=".32"/>
    <path d="M0 86L57 58 82 68 117 51 161 68 192 47 213 62 236 55 280 73V100H0Z" fill="#536776"/>
    <path d="M0 74L45 91 131 64 186 77 230 68 280 84V100H0Z" fill="#2a3e4e"/>
    <path d="M167 82V43h6V27h3V8h2v19h3v16h6v39M0 80h18V67h12v19h19V70h8v19h33V68h18v8h35V60h12v19h46V67h19v15h16V59h16v16h28v25H0Z" fill="#172732"/>
    <path d="M176 42v30m-4-25v13m10-13v22m-83 6v9m147-19v10M15 92h98m7 0h78m34 0h31" stroke="#e3c08b" stroke-width="1.5" stroke-dasharray="3 3"/>
  </svg>`
  const directory = list => `<div class="soc-home">
    <div class="soc-night">
      ${night}<div class="soc-wallet"><span class="label">Balance</span><div>${list.length===9?'1,275':'80'} <small>MOON</small></div></div>
      <button data-go="goals" class="soc-mission"><span class="spread"><span class="label">Goals / Tonight</span><span class="value">1 / 3</span></span>
      <span class="soc-progress"></span><span class="spread"><span class="item">Eat 2 meals</span>${icon('right',16)}</span></button>
    </div>
    <div class="soc-links">${['shop','owned','album','stats','wraps','events','vip','store'].map(k=>{
      const item=list.find(([,id])=>id===k)
      return item?`<button class="line" data-go="${list.length<9&&k==='shop'?'short':k}">${icon(item[2],20)}${item[0]}</button>`:''
    }).join('')}</div></div>`
  bind('moon','Directory',()=>panel('Moon',directory(nav),'','Night 12','wide'),
    'Nine destinations on one plane. Remember focus per tab. Gift from an item in the shop. Confirm its recipient before spending.')
  bind('moonPolicy','Restricted profile',()=>panel('Moon',directory(nav.filter(([,id])=>id!=='store')),'','Store unavailable','wide'),
    'Policy-hidden store. Remove paid product and gift actions from every entry point when disallowed.')
  // Original catalogue illustrations. In-game, one rotating preview replaces the selected illustration.
  function art(kind,flip=false) {
    const sticks = (finish,trim) => [0,14].map(d=>`<g transform="rotate(-43 60 40) translate(${d-7},0)">
      <path d="M56 -7h8l-2 92h-4z" fill="${finish}"/><path d="M57 -6v27m1 7v48" stroke="#fff" opacity=".5"/>
      <path d="M56 1h8m-8 3h8m-8 14h8" stroke="${trim}" stroke-width="2"/>
      <path d="M60 7l3 4-3 4-3-4z" fill="${trim}"/></g>`).join('')
    const shapes = {
      brass:sticks('#c79250','#ffe1a0'), red:sticks('#a83439','#ffc778'),
      shell:sticks('#0f1216','#88e1dc'), lacquer:sticks('#302426','#eda775'),
      steel:sticks('#87949e','#dde8f0'), obsidian:sticks('#0c0c11','#bbcfff'),
      bowl:`<ellipse cx="60" cy="64" rx="19" ry="6" fill="#6e978e"/>
        <path d="M12 29q8 38 48 38t48-38" fill="#83ada2"/><ellipse cx="60" cy="29" rx="48" ry="15" fill="#cae6d8"/>
        <ellipse cx="60" cy="29" rx="44" ry="12" fill="#507b73"/><ellipse cx="60" cy="33" rx="32" ry="8" fill="#71998d"/>
        <path d="M24 44q6 12 18 14" fill="none" stroke="#c4e7db" stroke-width="3"/>`,
      move:`<g stroke="#c1dfe3" fill="none" stroke-width="7" stroke-linecap="round" stroke-linejoin="round">
        <path d="M36 72l14-22 12-3 8-21m-8 21 18 6-4 20M33 12v16h34l18-9 10 16"/>
        <circle cx="65" cy="12" r="5" fill="#c1dfe3"/></g>`,
      heart:`<path fill="#e89898" d="M60 74L22 37C2 9 42-6 60 17 78-6 118 9 98 37Z"/>`
    }
    return `<svg class="soc-art" viewBox="0 0 120 80" aria-hidden="true"><g transform="${flip?'translate(120 0) scale(-1 1)':''}">${shapes[kind]}</g></svg>`
  }
  const goods = [
    ['Bangjja brass set',200,'brass'],['Red lacquer',150,'red'],['Najeon chopsticks',300,'shell'],
    ['Titanium 2100',300,'steel'],['Celadon makgeolli bowl',200,'bowl'],['Lacquer chopsticks',150,'lacquer'],
    ['Tutting',300,'move'],['Finger heart',300,'heart']
  ]
  const card = i => tile('product',art(goods[i][2])+info(goods[i][0],amount(goods[i][1]))).replace('<button',`<button data-sku="${i}"`)
  let sku=0, recipient='Minji', ownedSku=0, unlockedMove=false, unlockedHeart=false, guardUntil=0
  // Display.ConfirmGuard is 0.4 seconds. The frozen pending board remains separately selectable.
  document.addEventListener('click',e=>{
    const target=e.target.closest('[data-go]')?.dataset.go
    if(['buy','giftConfirm','storePreview'].includes(target))guardUntil=performance.now()+400
    if(['buyWait','sent','robloxWait'].includes(target)&&performance.now()<guardUntil){
      e.stopPropagation()
      return
    }
    if(target==='buyWait'){
      setTimeout(()=>{
        if(document.getElementById('game')?.dataset.state!=='buyWait')return
        ownedSku=sku
        if(sku===6)unlockedMove=true
        if(sku===7)unlockedHeart=true
        go('bought')
      },900)
    }
    if(target==='owned')sku=ownedSku
  },true)
  document.addEventListener('click',e=>{
    const t=e.target.closest('[data-sku],[data-recipient]')
    if(t?.dataset.sku) sku=Number(t.dataset.sku)
    if(t?.dataset.recipient) recipient=t.dataset.recipient
  },true)
  ;['shop','shopMore'].forEach((id,page)=>bind(id,page?'Shop / More':'Shop',()=>panel('Shop',
    `<div class="soc-stock">${grid(2,goods.slice(page*4,page*4+4).map((_,i)=>card(i+page*4)).join(''))}</div>`,
    grid(3,back()+btn(icon('left',16)+' Prev',page?'shop':'',page?'secondary':'disabled')+btn('Next '+icon('right',16),page?'':'shopMore',page?'disabled':'secondary')),
    (page+1)+'/2 &nbsp; '+amount('1,275'),'wide'),
    'A sample across slots. Each page shows four complete items. In production include slot selection and remember the active item.'))
  const product = (mode='preview') => {
    const [name,price,key]=goods[sku], played=sku>=6
    const paid=['sent','bought','worn'].includes(mode)
    const balance = (1275-price).toLocaleString('en-US')
    const preview = `<div class="soc-brand">${art(key,mode==='turn')}</div>`
    const totals = row('Price',amount(price))+row('Left',amount(balance))
    const states = {
      preview:['Shop',row('Price',amount(price))+btn('Turn','productTurn','tertiary'),grid(3,back(sku>3?'shopMore':'shop')+btn('Gift','gift')+btn('Buy','buy','primary'))],
      turn:['Shop',row('Price',amount(price))+btn('Turn','product','tertiary'),grid(3,back(sku>3?'shopMore':'shop')+btn('Gift','gift')+btn('Buy','buy','primary'))],
      buy:['Buy?',totals,pair(btn('Cancel','product'),btn('Confirm '+price+' MOON','buyWait','spend'))],
      giftConfirm:['Gift to '+recipient+'?',`<span class="hint">@${recipient}</span>`+totals,pair(btn('Cancel','gift'),btn('Send '+price+' MOON','sent','spend'))],
      waiting:['Buying',row('Waiting',amount(price)),btn('Waiting','','disabled')],
      bought:['Bought',row('In owned',icon('check')),played?btn(sku===6?'Dance':'Emote',sku===6?'dance':'emote','primary'):pair(back('owned'),btn('Equip','worn','primary'))],
      worn:['Owned',row('Worn',icon('check')),pair(back('owned'),btn('Remove','bought'))],
      sent:['Gift sent',row('To',recipient),btn('Done','moon','primary')],
      failed:['Not sent',row('Player left','Nothing spent'),pair(back('shop'),btn('Pick again','gift','primary'))],
      short:['Not enough MOON',row('Price',amount(price))+row('Need',amount(price-80)),pair(back('moonPolicy'),btn('Goals','goals'))]
    }
    const [title,body,foot]=states[mode]
    return panel(title,pair(preview,`<div class="stack">${info(name,played?'Played':'At your table')}${body}</div>`),foot,amount(mode==='short'?80:paid?balance:'1,275'),'wide')
  }
  for (const [id,label,mode] of [
    ['product','Item','preview'],['productTurn','Turn','turn'],['buy','Review purchase','buy'],
    ['buyWait','Await server','waiting'],['bought','Bought','bought'],['worn','Worn','worn'],
    ['giftConfirm','Review gift','giftConfirm'],['sent','Sent','sent'],['giftError','Player left','failed'],['short','Shortfall','short']
  ]) bind(id,label,()=>product(mode),mode==='waiting'?'Sample confirmation resolves to Bought. Selecting this board directly freezes the request. Never retry an unresolved transaction.':'No debit before confirmation. Spending is final on server acceptance.')
  bind('gift','Recipient',()=>panel('Gift to',row(goods[sku][0],amount(goods[sku][1]))+
    ['Minji','Jisoo','Tae','MoonlightGuestSeoul7'].map(name=>tile('giftConfirm',icon('people')+info(name,'@'+name)+icon('right')).replace('<button',`<button data-recipient="${name}"`)).join(''),back('product')),'Only eligible recipients in this server. Bind to user ID. Check eligibility again before spending.')
  bind('giftEmpty','Nobody eligible',()=>panel('Gift to',row(goods[sku][0],amount(goods[sku][1]))+'<div class="hint">No one here without it</div>',back('product')))
  bind('owned','Owned',()=>panel('Owned',tile('bought',art(goods[ownedSku][2])+info(goods[ownedSku][0],ownedSku<6?'Equip':'Play')+icon('right')).replace('<button',`<button data-sku="${ownedSku}"`),back()))
  bind('ownedEmpty','Empty inventory',()=>panel('Owned','<div class="hint">Nothing yet</div>',btn('Open shop','shop','primary')))
  bind('moonUnavailable','Profile unavailable',()=>panel('Moon',row('Profile unavailable','Saving off'),btn('Events','events')))
  bind('moonLoading','Loading',()=>panel('Moon',row('Profile','Loading…')))
  bind('moonWorst','Long values',()=>panel('Gift to',row('MoonlightGuestSeoul7',icon('people'))+row('Celadon makgeolli bowl',amount('12,500')),pair(back('gift'),btn('Send 12,500 MOON','','disabled')),amount('9,999,999'),'wide'),'Stress fixture only. No real item at this price. Wrap names before shrinking amounts.')

  // KitStore has prices but no product IDs. The sale fixture is intentionally separate.
  const storeTabs = [['Passes','store'],['Packs','packs'],['Moments','moments']]
  const shelves = [
    [['VIP',499,'Gold title, VIP set, 1.5x MOON'],['Double MOON',299,'2x MOON from play'],['Gift pass',99,'Gift premium items'],['Photo extras',149,'Filters, frames, stamp'],['Bartender pass',149,'Unlock bar shifts'],['Chef pass',199,'Unlock cook and pass'],['DJ pass',299,'Unlock the decks']],
    [['500 MOON',99,'500 MOON'],['1,650 MOON',249,'1,500 MOON +150 bonus'],['6,250 MOON',699,'5,000 MOON +1,250 bonus']],
    [['Drone show',99,'Over the skyline for all'],['Confetti',25,'Over the Eclipse floor']]
  ]
  storeTabs.forEach(([name,id],i)=>bind(id,name,()=>panel('Store',tabs(storeTabs,id)+
    shelves[i].map(([title,cost,line])=>`<div class="spread soc-strip">${info(title,line)}<span class="value">R$ ${cost}</span></div>`).join(''),back(),'Not on sale yet'),'No active IDs in KitStore. Reference prices only. Suppress this tab entirely when policy disallows it.'))
  bind('storePreview','Robux review fixture',()=>panel('500 MOON',row('For you','R$ 99')+row('You have',amount('1,275'))+row('Becomes',amount('1,775'))+
    '<span class="hint">Roblox confirms the price</span>',pair(btn('Cancel','packs'),btn('Buy R$ 99','robloxWait','spend'))),'Illustrative configured pack only. A native Roblox prompt would own the final purchase.')
  bind('robloxWait','Platform pending',()=>panel('500 MOON',row('Roblox','Waiting'),btn('Waiting','','disabled')),'Suppress input behind the native prompt. Reconcile the receipt before showing success.')
  bind('storeQueue','Moment queue fixture',()=>panel('Moments',row('Now','Drone show')+row('Next','Confetti')+row('VIP daily confetti','Free'),btn('Free confetti','momentConfirm','primary'),'Eclipse'),'Eligible VIP in ECLIPSE, daily allowance unused. Replace action with Full at capacity.')
  bind('momentConfirm','Free moment',()=>panel('Confetti?',row('VIP daily confetti','Free'),pair(btn('Cancel','storeQueue'),btn('Confirm','momentQueued','primary'))))
  bind('momentQueued','Queued',()=>panel('Moments',row('Now','Drone show')+row('Next','Confetti')+row('Your confetti','Queued'),back()))
  const goals = [['First night','firstNight'],['Tonight','goals'],['Week','week']]
  const quests = [
    [['Sit and order','Done'],['Eat a meal','Done'],['Raise a toast','0/1'],['Buy your first item','0/1'],['Work your first shift','0/1'],['Find Eclipse','0/1']],
    [['Eat 2 meals','1/2'],['Take a photo','Done'],['Gift someone','0/1']],
    [['Work 3 shifts','1/3'],['Eat 6 meals','2/6'],['Collect a new photocard','Done'],['Play a good set','0/1'],['Reach a new rank','0/1']]
  ]
  const facts = rows => rows.map(([a,b])=>row(a,b)).join('')
  goals.forEach(([name,id],i)=>bind(id,name,()=>panel('Goals',tabs(goals,id)+
    facts(quests[i])+row('All '+quests[i].length,amount([50,20,100][i])),
    pair(back(),i===1?btn('Swap','swap'):btn('Invite','inviteFriend')),amount([25,20,40][i])+' each','wide')))
  bind('swap','Goal swap',()=>panel('Swap?',row('Goal','Gift someone'),pair(btn('Cancel','goals'),btn('Swap','swapped','primary'))))
  bind('swapped','Replaced goal',()=>panel('Goals',tabs(goals,'goals')+facts([...quests[1].slice(0,2),['Meet a star','0/1']]),back(),'Tonight','wide'))
  bind('inviteFriend','Friend invite',()=>panel('Bring a friend',row('Roblox','Invite'),back('goals')),'The system invite sheet takes focus. The mockup sends no invitation.')
  bind('stats','Stats',()=>panel('Stats',facts([['Meals eaten',12],['Perfectly grilled',43],['Toasts',17],['Shifts',4],['Drinks mixed',23],['Venues visited',6],['Photocards',3],['Nights out',8]]),back()))
  bind('events','Events',()=>panel('Events',facts([['Started by','Automatic'],['Ends','At dawn'],['Every 3 nights','Tonight'],['Players','23'],['Weather','Rain'],['Crowd','Busy']]),back(),'Night 12'))
  bind('eventsOff','Events off',()=>panel('Events',facts([['Event','Off'],['Night 12','Tomorrow'],['Weather','Clear']]),back(),'Night 11'))
  const stars = ['Han Seoah','Lena Kwon','Mara Jung']
  const portrait = i => `<svg class="soc-art" viewBox="0 0 85 82" aria-hidden="true">
    <rect width="85" height="82" rx="4" fill="${['#aa6951','#43657b','#486d68'][i]}"/>
    <circle cx="55" cy="26" r="23" fill="#ffe4ac"/>
    <path d="M7 82Q10 51 39 53T79 82Z" fill="#20252b"/>
    <path d="M18 59V32Q24 1 53 14Q72 22 68 58Z" fill="#161b21"/>
    <path d="M30 38l17-15 9 10-2 12-8 7v9l-10-4v-7Z" fill="#e1ab87"/>
    <path d="M27 72l10-15 8 7 7-12 13 19" fill="none" stroke="#c69667" stroke-width="2"/></svg>`
  bind('album','Photocards',()=>panel('Album',stars.map((name,i)=>tile('star'+i,portrait(i)+info(name,'Collected')+icon('right'))).join('')+row('Unbroken','0 / 5'),back(),'3 / 11'))
  stars.forEach((name,i)=>{
    const face='star'+i
    bind(face,name,()=>panel(name,`<div class="soc-brand">${portrait(i)}</div>`,grid(3,back('album')+btn('Flip',face+'Back')+btn('Hold',face+'Hold','primary'))))
    bind(face+'Back',name+' reverse',()=>panel(name,row('Collected','2026-11-08'),btn('Flip',face)))
    bind(face+'Hold',name+' in hand',()=>panel(name,row('In hand',icon('check')),btn('Put away',face)))
  })

  const moves=[
    ['Jacking','Cutting shapes','Berlin sway','Liquid','Tutting'],
    ['Hakken','Jumpstyle','Jumpstyle pair','Running man','T-step','Stomp'],
    ['Bounce','Two-step','Arm sway','Fist pump','Shuffle','Jump','Spin','Hands-up wave','Classic 1','Classic 2','Classic 3']
  ]
  const danceTabs=[['Club','dance'],['Hard','danceHard'],['More','danceMore']]
  const slider = (name,min,max,step,value,suffix) =>
    `<label class="line"><span class="label">${name}</span><input type="range" min="${min}" max="${max}" step="${step}" value="${value}" aria-label="${name}" data-unit="${suffix}"><output class="value">${value}${suffix}</output></label>`
  document.addEventListener('input',e=>{
    if (e.target.matches('.soc-dance input')) e.target.nextElementSibling.textContent=e.target.value+e.target.dataset.unit
  })
  const decorate = (html,key,value)=>html.replace('<button',`<button data-${key}="${value}"`)
  let activeMove='', gear=false
  document.addEventListener('click',e=>{
    const key=e.target.closest('[data-move]')?.dataset.move
    if(key==='gear') gear=!gear
    else if(key) activeMove=activeMove===key?'':key
  },true)
  function dancePage(i,club=true) {
    const target=club?danceTabs[i][1]:'away'+i
    const move=name=>decorate(btn((name===activeMove?icon('check',16):'')+name,target), 'move',name)
    const equipment=decorate(btn('Glowsticks '+(gear?'on':'off'),target),'move','gear')
    const items=moves[i].slice(0,i===0?-1:undefined).map(move).join('')
    const locked = i===0?(unlockedMove?move('Tutting'):decorate(btn(icon('lock',16)+'Tutting / 300 MOON','product'),'sku',6)):''
    return panel('Dance',tabs(club?danceTabs:danceTabs.map(([name],j)=>[name,'away'+j]),club?target:'away'+i)+grid(2,items)+locked+
      `<div class="stack soc-dance">${slider('Speed',.5,club?1.5:2,club?.5:.01,1,'×')}${club?slider('Shake',0,200,10,100,'%'):''}</div>`,
      grid(gear&&club?3:2,move('Random')+equipment+(gear&&club?btn('Throw','danceThrow','primary'):'')),activeMove||'','wide dance-sheet')
  }
  danceTabs.forEach(([name,id],i)=>register(id,'Dance',name,()=>dancePage(i),'Select the active move again to stop. Glowsticks persist across moves. Locked choices open the matching item.'))
  danceTabs.forEach(([name],i)=>register('away'+i,'Dance','Away / '+name,()=>dancePage(i,false),'Shake and Throw appear in show venues. Eligible double-time dances extend the notched slider to 2×.'))
  register('danceThrow','Dance','Throw',()=>panel('Glowsticks',row('Thrown','Cooling down'),back('dance')),'Throw in the current camera direction. Wait for the server cooldown before enabling again.')
  const gestures=['Toast','Bow','Wave','Point','Cheer','Laugh']
  const emoteTabs=[['Gestures','emote'],['Moon','emoteMoon'],['Poses','poses']]
  const pose = n => `<svg class="soc-pose" viewBox="0 0 30 32" aria-hidden="true" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" fill="none">
    <circle cx="${n===1?20:15}" cy="5" r="3"/><path d="M15 20l${n===1?'4':'0'} -10M9 29l6-9 6 9M16 13${['l-8 4 -4 -9 M15 13l10 7','l6 7 6 -1 M16 13l-5 7','l-9 7 M15 13l8 1 3 -11','l-9 7 M15 13h13','l-11 -9 M15 13l11 -9','l-9 4 6 1 M15 13l9 5 -6 1'][n]}"/></svg>`
  register('emote','Emote','Gestures',()=>panel('Emote',tabs(emoteTabs,'emote')+
    grid(3,gestures.map((g,n)=>btn(pose(n)+g,'idle')).join('')),'','Q / E','wide'),
    'A short grid replaces radial targeting on touch. B opens the chooser. Q and E cycle pages. Show Poses only while seated.')
  register('emoteMoon','Emote','Collected',()=>panel('Emote',tabs(emoteTabs,'emoteMoon')+
    pair(btn('Cap flick','idle'),btn('Cheers','idle'))+btn('Deep bow','idle')+(unlockedHeart?btn('Finger heart','idle'):decorate(btn(icon('lock')+' Finger heart / 300 MOON','product'),'sku',7)),'','Seated','wide'))
  register('poses','Emote','Seated poses',()=>panel('Emote',tabs(emoteTabs,'poses')+
    grid(2,['Lean back','Cross legs','Chin rest','Arm back'].map(p=>btn(p,'idle')).join('')),'','Seated','wide'))
  const cameraStep = (name,x,low,high,step)=>`<div class="line"><span class="label">${name}</span>
    ${decorate(btn(icon('minus'),'','secondary'),'camera-step',-step)}
    <output class="value soc-read" data-low="${low}" data-high="${high}">${x}</output>
    ${decorate(btn(icon('plus'),'','secondary'),'camera-step',step)}</div>`
  document.addEventListener('click',e=>{
    const button=e.target.closest('.soc-photo [data-camera-step]')
    if(!button)return
    const out=button.parentElement.querySelector('output')
    out.textContent=Math.max(out.dataset.low,Math.min(out.dataset.high,+out.textContent+Number(button.dataset.cameraStep)))
  })
  const hide=target=>`<template data-photo-destination="${target}"></template>`
  document.addEventListener('click', e=>{
    if(e.target.id!=='scene')return
    const next=e.target.querySelector('[data-photo-destination]')
    if(next){e.stopPropagation();go(next.dataset.photoDestination)}
  },true)
  const photo = (pass=false)=>hide(pass?'extraHidden':'photoHidden')+glass('soc-photo',
    `<div class="line">${cameraStep('Speed',8,2,24,2)}${cameraStep('FOV',70,20,90,5)}${btn('Exit','idle')}</div>
    <div class="hint soc-keys">WASD fly &nbsp; E/Q up/down &nbsp; Drag to look &nbsp; Wheel FOV<br>Z/X speed &nbsp; Click to hide &nbsp; P exit</div>
    <div class="hint soc-taps">Drag to look &nbsp; Stick to fly &nbsp; Tap to hide</div>`+
    (pass?grid(3,btn('Filter','photoFilter')+btn('Frame','photoFrame')+btn('Stamp','photoStamp')):btn('Photo extras','store','tertiary')))+
    glass('soc-touch',btn('Up','photo')+btn('Down','photo'))
  register('photo','Photo','Free camera',()=>photo(),'Drag on the scene to look, tap to hide. Hold Up or Down for altitude. Left stick flies, right stick looks, shoulders change height. The camera is static in this prototype.')
  register('extraHidden','Photo','Clean frame with pass',()=>hide('photoExtras'),'Tap to return to extras.')
  register('photoHidden','Photo','Clean frame',()=>hide('photo'),'Tap the scene to return. No HUD or capture overlay. Use platform screenshot controls.')
  register('photoExtras','Photo','Extras unlocked',()=>photo(true),'For pass holders and eligible staff.')
  const looks = ['Film','Noir','Neon night','Warm hanji','City cyan','Soft glow']
  const filters=['sepia(.45)','grayscale(1)','saturate(1.7)','sepia(.65)','hue-rotate(150deg)','brightness(1.25)']
  register('photoFilter','Photo','Filters',()=>panel('Filter',grid(2,looks.map((name,i)=>btn(name,'filter'+i)).join('')),back('photoExtras')))
  looks.forEach((name,i)=>register('filter'+i,'Photo',name,()=>`<div class="soc-cover" style="backdrop-filter:${filters[i]}"></div>`+hide('photoFilter'),'Tap the preview to return. Filter colouring is indicative.'))
  register('photoFrame','Photo','Frames',()=>panel('Frame',grid(2,['Photocard','Filmstrip','Instant','Black border'].map((f,i)=>btn(f,'frame'+i)).join('')),back('photoExtras')))
  ;['','border:12px dashed #16171b;border-width:0 12px','border-width:14px 14px 50px','border:12px solid black'].forEach((frame,i)=>register('frame'+i,'Photo',['Photocard','Filmstrip','Instant','Black border'][i],()=>`<div class="soc-frame" style="${frame}"></div>`+hide('photoFrame'),'Tap the preview to return.'))
  register('photoStamp','Photo','Stamp',()=>hide('photoExtras')+'<span class="soc-stamp">달빛<br>MOONLIGHT</span>','Uses the existing bilingual photo stamp. Tap to return.')
})()
