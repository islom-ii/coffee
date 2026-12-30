'use strict';
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {onDocumentWritten}=require('firebase-functions/v2/firestore');
const {onValueCreated}=require('firebase-functions/v2/database');
const {onSchedule}=require('firebase-functions/v2/scheduler');
const admin=require('firebase-admin');
const {check,price,promo,rate,canMove,cells,guestMessage}=require('./domain');
const dispatch=require('./dispatch');
admin.initializeApp();
const db=admin.firestore(), FV=admin.firestore.FieldValue;
const safe=s=>{check(typeof s==='string'&&/^[a-zA-Z0-9_-]{1,128}$/.test(s),'Неверный идентификатор');return s};
const ref=(c,id)=>db.collection(c).doc(safe(id));
const short=(s,n=250)=>String(s||'').trim().slice(0,n);
const local=at=>new Date(at+21600000).toISOString();
const {access,inviteStaff,authorized}=require('./access');
exports.access=onCall({memory:'512MiB',concurrency:4},request=>access(admin,request));
exports.action=onCall(async request=>{
 const uid=request.auth?.uid;
 if(!uid)throw new HttpsError('unauthenticated','Войдите в приложение');
 const x=request.data||{},now=Date.now(),me=ref('users',uid),op=x.op;
 try{
 if(op==='staff'){
 const actor=(await me.get()).data();
 if(!authorized(request.auth,actor))throw new HttpsError('permission-denied','Войдите заново');
 return await inviteStaff(db,actor,x);
 }
 return await db.runTransaction(async tx=>{
 const read=async r=>(await tx.get(r)).data();
 const u=await read(me);check(authorized(request.auth,u),'Сначала войдите');
 if(op==='quote'){check(u.role==='guest'&&Number.isSafeInteger(x.subtotal),'Проверьте корзину');return promo(await read(ref('promoCodes',x.code)),x.subtotal,uid,now);}
 if(op==='order'||op==='book'){
 const branchId=safe(x.branchId),b=await read(ref('branches',branchId));
 check(b&&u.role==='guest','Филиал не найден');
 const tableNo=Number(x.tableNo||0);
 const table=b.tables.find(t=>t.no===tableNo);
 if(op==='book'){
 const start=x.start,hh=local(start).slice(11,16);
 check(table&&Number.isInteger(x.guests)&&x.guests>0&&x.guests<=table.seats,'Недостаточно мест');
 check(start>now&&start<now+32*86400000&&hh>='10:00'&&hh<='22:00','Недоступное время');
 const locks=cells(branchId,tableNo,start).map(id=>ref('locks',id));
 const busy=await tx.getAll(...locks);
 check(!busy.some(d=>d.exists),'Стол уже занят на это время');
 const booking=db.collection('bookings').doc();
 for(const r of locks)tx.create(r,{bookingId:booking.id,branchId,tableNo,start});
 tx.create(booking,{branchId,guestId:uid,tableNo,start,guests:x.guests,wish:short(x.wish),status:'pending',createdAt:now});
 return booking.id;
 }
 check(['delivery','pickup','dineIn'].includes(x.type),'Тип заказа');
 const delivery=x.type==='delivery';
 if(x.type==='dineIn')check(table,'Номер стола не найден');
 const scheduled=x.scheduledAt||now,hh=local(scheduled).slice(11,16);
 check(scheduled>=now&&hh>=b.openAt&&hh<b.closeAt,'Выберите время в часы работы');
 if(x.scheduledAt)check(scheduled%1800000===0&&scheduled<now+2*86400000,'Недоступный слот');
 const current=local(now).slice(11,16);
 if(current<b.openAt||current>=b.closeAt)check(local(scheduled).slice(0,10)===local(now+86400000).slice(0,10),'Закрыто. Выберите завтра');
 check(Array.isArray(x.lines)&&x.lines.length>0&&x.lines.length<=100,'Пустая корзина');
 const ids=[...new Set(x.lines.map(l=>safe(l.id)))];
 const docs=await tx.getAll(...ids.map(id=>ref('dishes',id)));
 const stop=await tx.getAll(...ids.map(id=>ref('branches/'+branchId+'/stopList',id)));
 const items=price(x.lines,new Map(docs.map(d=>[d.id,d.data()])),new Set(stop.filter(d=>d.exists).map(d=>d.id)));
 const subtotal=items.reduce((v,l)=>v+l.itemTotal,0);
 const address=dispatch.destination(x,b);
 const zone=delivery?b.deliveryZones.find(z=>z.name===x.zone):null;
 if(delivery)check(zone&&short(x.address)&&subtotal>=zone.minOrder,'Проверьте адрес, район и минимум доставки');
 check(Number.isInteger(x.persons)&&x.persons>=0&&x.persons<=50,'Количество приборов');
 check((x.type==='dineIn'?['atTable']:['card','cash']).includes(x.payment),'Способ оплаты');
 let discount=0,code=null;
 if(x.promoCode){
 code=ref('promoCodes',x.promoCode);
 discount=promo(await read(code),subtotal,uid,now);
 }
 const used=x.spend?Math.min(u.bonusBalance,Math.floor((subtotal-discount)*.3)):0;
 const total=subtotal-discount-used+(zone?.price||0);
 check(x.total===total,'Цены изменились, проверьте корзину');
 const counter=ref('counters',branchId+'_'+local(now).slice(0,10));
 const number=((await read(counter))?.number||0)+1;
 const order=db.collection('orders').doc();
 tx.set(counter,{number});
 if(code)tx.update(code,{usedBy:FV.arrayUnion(uid),usedCount:FV.increment(1)});
 if(used){tx.update(me,{bonusBalance:FV.increment(-used)});tx.create(ref('bonusHistory',order.id+'_spend'),{uid,amount:-used,orderId:order.id,createdAt:now});}
 const created={number,branchId,guestId:uid,phone:u.phone,items,subtotal,deliveryPrice:zone?.price||0,total,discount,bonusUsed:used,promoCode:x.promoCode||null,type:x.type,tableNo,...address,zone:zone?.name||'',persons:x.persons,comment:short(x.comment),payment:x.payment,status:'new',createdAt:now,scheduledAt:scheduled,statusHistory:[{status:'new',by:uid,at:now}]};
 tx.create(order,created);
 dispatch.project(tx,ref,order.id,created);
 return order.id;
 }
 if(op==='bookingStatus'){
 const r=ref('bookings',x.id),o=await read(r);
 const own=o.guestId===uid&&x.to==='cancelled'&&o.start-now>=7200000;
 check(own||(u.role==='admin'&&o.branchId===u.branchId),'Отмена доступна за два часа до брони');
 check((o.status==='pending'?['confirmed','rejected','cancelled']:o.status==='confirmed'?['visited','noShow','cancelled']:[]).includes(x.to),'Бронь уже изменена');
 if(['cancelled','rejected','noShow'].includes(x.to))for(const id of cells(o.branchId,o.tableNo,o.start))tx.delete(ref('locks',id));
 tx.update(r,{status:x.to});return true;
 }
 const r=ref('orders',x.id),o=await read(r);
 check(o,'Заказ не найден');
 if(op==='review'){
 check(uid===o.guestId&&o.status==='completed'&&Number.isInteger(x.rating)&&x.rating>=1&&x.rating<=5,'Заказ ещё не завершён');
 tx.create(ref('reviews',x.id),{orderId:x.id,guestId:uid,branchId:o.branchId,rating:x.rating,text:short(x.text),tags:x.tags||[],createdAt:now});return true;
 }
 check(u.role==='guest'?o.guestId===uid:u.branchId===o.branchId,'Нет доступа');
 if(op==='claim'){
   // Re-reading the order on transaction retries permits exactly one winner.
   const assigned=dispatch.claim(o,u,uid);
   tx.update(r,assigned);
   dispatch.project(tx,ref,x.id,{...o,...assigned});
   return true;
 }
 if(op==='assign'){
 check(u.role==='admin'&&o.type==='delivery'&&['accepted','cooking','ready'].includes(o.status),'Нельзя назначить курьера');
 const c=await read(ref('users',x.courierId));
 check(c?.role==='courier'&&c.branchId===o.branchId,'Курьер другого филиала');
 const assignment={courierId:x.courierId,courier:c.name,courierPhone:c.phone};
 tx.update(r,assignment);
 dispatch.project(tx,ref,x.id,{...o,...assignment});
 return true;
 }
 if(op==='check'){
 check(u.role==='kitchen'&&o.status==='cooking'&&Number.isInteger(x.index)&&o.items[x.index],'Неверная позиция');
 o.items[x.index].done=!!x.done;tx.update(r,{items:o.items});dispatch.project(tx,ref,x.id,o);return true;
 }
 check(op==='move'&&canMove(o,u,uid,x.to),'Переход запрещён');
 const update={status:x.to,statusHistory:FV.arrayUnion({status:x.to,by:uid,at:now})};
 if(x.to==='accepted'||(x.to==='cooking'&&!o.acceptedAt))update.acceptedAt=now;
 if(x.to==='ready')update.readyAt=now;
 if(x.to==='cancelled'){
 check(short(x.reason),'Укажите причину');update.cancelReason=short(x.reason);
 if(o.bonusUsed){tx.update(ref('users',o.guestId),{bonusBalance:FV.increment(o.bonusUsed)});tx.create(ref('bonusHistory',x.id+'_refund'),{uid:o.guestId,amount:o.bonusUsed,orderId:x.id,createdAt:now});}
 }
 if(x.to==='completed'){
 const guest=ref('users',o.guestId),p=await read(guest);
 const amount=Math.floor(o.total*rate(p.totalSpent)/100),spent=p.totalSpent+o.total;
 tx.update(guest,{totalSpent:spent,bonusBalance:FV.increment(amount),loyaltyLevel:spent>=50000?'Gold':spent>=20000?'Silver':'Bronze'});
 tx.create(ref('bonusHistory',x.id+'_earn'),{uid:o.guestId,orderId:x.id,amount,createdAt:now});
 update.completedAt=now;
 }
 tx.update(r,update);
 dispatch.project(tx,ref,x.id,{...o,...update});
 return true;
 });
 }catch(e){if(e instanceof HttpsError)throw e;throw new HttpsError('failed-precondition',e.code?'Операция недоступна или уже выполнена':e.message)}
});
async function push(user,title,body,route,id,doc){
 const category=route==='calls'?'orders':route;
 if(!Array.isArray(user?.fcmTokens)||user.notifySettings?.[category]===false)return;
 const tokens=[...new Set(user.fcmTokens.filter(t=>typeof t==='string'&&t.length))].slice(-10);
 if(!tokens.length)return;
 const key=category+'-'+id;
 const result=await admin.messaging().sendEachForMulticast({
   tokens,notification:{title,body},data:{route,id},
   android:{priority:'high',notification:{sound:'default',channelId:'foodpoint',tag:key}},
   apns:{headers:{'apns-priority':'10','apns-push-type':'alert','apns-collapse-id':key.slice(0,64)},
     payload:{aps:{sound:'default',threadId:key}}}
 });
 const expired=[];
 result.responses.forEach((item,i)=>{
   if(item.success)return;
   if(['messaging/registration-token-not-registered','messaging/invalid-registration-token'].includes(item.error?.code))expired.push(tokens[i]);
   else console.warn('FCM send failed',item.error?.code);
 });
 if(doc&&expired.length)await doc.update({fcmTokens:FV.arrayRemove(...expired)});
}
async function sendOrderEvent(order,id,event){
 const {role,uid,body,route}=event;
 const deliver=d=>{
   const user=d.data();
   if(user?.role!==role || (role!=='guest'&&user.branchId!==order.branchId))return;
   return push(user,'FoodPoint',body,route,id,d.ref);
 };
 if(uid)return deliver(await ref('users',uid).get());
 if(role==='guest')return;
 const team=await db.collection('users').where('branchId','==',order.branchId).where('role','==',role).get();
 return Promise.all(team.docs.map(deliver));
}
async function notifyAdmins(branch,body,route,id){
 const admins=await db.collection('users').where('branchId','==',branch).where('role','==','admin').get();
 await Promise.all(admins.docs.map(d=>push(d.data(),'FoodPoint',body,route,id)));
}
const guestPush=async (uid,body,route,id)=>push((await ref('users',uid).get()).data(),'FoodPoint',body,route,id);
exports.changes=onDocumentWritten('{collection}/{id}',async e=>{
 const {collection:c,id}=e.params,a=e.data.after.data(),b=e.data.before.data();if(!a)return;
 if(c==='orders'){
   const events=dispatch.events(a,b);
   if(!events.length)return;
   // Firestore triggers can arrive out of order; avoid alerting a stale courier.
   const current=(await e.data.after.ref.get()).data();
   if(!current)return;
   return Promise.all(events.filter(event=>{
     if(event.role==='kitchen'||event.role==='admin')return ['new','accepted'].includes(current.status);
     if(event.role==='courier'&&current.courierId!==a.courierId)return false;
     return current.status===a.status;
   }).map(event=>sendOrderEvent(current,id,event)));
 }
 if(c==='bookings'){
 if(!b)return notifyAdmins(a.branchId,'Новая бронь · гостей '+a.guests,'bookings',id);
 if(b.status!==a.status)return guestPush(a.guestId,'Бронь · '+({confirmed:'подтверждена',rejected:'отклонена',cancelled:'отменена',visited:'визит',noShow:'неявка'})[a.status],'bookings',id);
 }
 if(c==='reviews'&&!b&&a.rating<=2)return notifyAdmins(a.branchId,'Оценка '+a.rating+' из 5','orders',a.orderId);
 if(c==='bonusHistory'&&!b&&a.amount>0)return guestPush(a.uid,'+'+a.amount+' бонусов','bonus',id);
});
exports.reminders=onSchedule('every 5 minutes',async()=>{
 const limit=Date.now()+7200000;
 const rows=await db.collection('bookings').where('status','==','confirmed').where('start','>',limit-300000).where('start','<=',limit).get();
 await Promise.all(rows.docs.map(r=>guestPush(r.data().guestId,'Через 2 часа ждём вас в FoodPoint','bookings',r.id)));
});
exports.support=onValueCreated('/support/{branch}/{guest}/messages/{mid}',async e=>{
 const {branch,guest}=e.params,m=e.data.val();
 const guestSent=m.senderId===guest;
 await e.data.ref.parent.parent.child('meta').update({lastAt:m.createdAt,lastMessage:short(m.text,80)||'Фото',senderId:m.senderId,guestId:guest,branchId:branch});
 return guestSent?notifyAdmins(branch,'Новое обращение','support',guest):guestPush(guest,'Ответ поддержки','support',branch);
});
