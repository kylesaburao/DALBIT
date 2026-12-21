// Sample destinations mirror the client flows. A breadcrumb is never a purchase or a submit.
(() => {
 const labels={idle:'Home',moon:'Moon',moonPolicy:'Moon',shop:'Shop',shopMore:'Shop',product:'Item',gift:'Gift',album:'Album',owned:'Owned',menu:'Menu',basket:'Order',send:'Send',sendTable:'Tables',party:'Party',work:'Work',staff:'Staff',decks:'Decks',mixdesk:'Mixer',dance:'Dance',photoExtras:'Photo',goals:'Goals',tokens:'Components',store:'Store',packs:'Packs'}
 const parents={shop:'moon',shopMore:'moon',product:'shop',gift:'product',album:'moon',owned:'moon',goals:'moon',mixdesk:'decks',basket:'menu',send:'menu',sendTable:'send',party:'menu',packs:'moon',store:'moon'}
 const roots={controls:'tokens',orders:'menu',mixedOrder:'menu',orderFull:'menu',sendEmpty:'menu',partyEmpty:'menu',ownedEmpty:'moon',vip:'moon',viplocked:'moon',vipout:'moon',vipsending:'moon',sentcar:'moon',vippending:'moon',viperror:'moon',viprequest:'moon',star0Back:'album',storeQueue:'moon',settingsInput:null}
 let fromShop='shop',giftFrom='product',dishFrom='menu'
 window.navInfo=(id,oldTarget)=>{
   const prev=window.routeSource
   if(id==='product'||id==='productTurn')fromShop=oldTarget||'shop'
   if(id==='dish'&&prev!==id)dishFrom=prev==='basket'?'basket':'menu'
   if(id==='gift'&&prev!=='gift'&&prev!=='giftConfirm')giftFrom=['shop','shopMore'].includes(prev)?prev:'product'
   let parent=roots[id]||oldTarget
   if(id==='dish')parent=dishFrom
   if(id==='gift')parent=giftFrom
   if(/^star\d+Back$/.test(id))parent='album'
   const trail=[],seen=new Set([id])
   while(parent&&states[parent]&&!seen.has(parent)){
     seen.add(parent)
     trail.unshift({id:parent,label:labels[parent]||states[parent].label})
     parent=parent==='product'?fromShop:parent==='gift'?giftFrom:parents[parent]
   }
   const title=({crate:'Tracks',cratea:'Tracks',product:'Item',productTurn:'Item',worn:'Equipped',moonWorst:'Review',dish:'Quantity'})[id]
   return {trail,title}
 }
})()
