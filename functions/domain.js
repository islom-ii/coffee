'use strict';
function check(ok,message){if(!ok)throw new Error(message)}
function price(lines,dishes,stops){
 check(Array.isArray(lines)&&lines.length&&lines.length<=100,'Проверьте корзину');
 return lines.map(l=>{
 const d=dishes.get(l.id);
 check(d&&!d.isHidden&&!stops.has(l.id),'Блюдо закончилось');
 check(Number.isInteger(l.n)&&l.n>=1&&l.n<=99,'Неверное количество');
 const keys=new Set(l.options||[]), modifiers=[];
 for(const g of d.modifierGroups||[]){
 const selected=g.options.filter(o=>keys.has(o.id));
 check((g.type!=='single'||selected.length<=1)&&(!g.required||selected.length),'Проверьте размер и добавки');
 for(const opt of selected){keys.delete(opt.id);modifiers.push(opt)}
 }
 check(!keys.size,'Добавка недоступна');
 const unit=modifiers.reduce((sum,o)=>sum+o.price,d.price);
 check(Number.isSafeInteger(unit)&&unit>0,'Проверьте цену');
 return {dishId:l.id,title:d.title,price:unit,quantity:l.n,modifiers,itemTotal:unit*l.n,done:false};
 });
}
function promo(p,sum,uid,now){
 check(p,'Промокод не найден');
 check(p.validTo>now,'Срок промокода истёк');
 check(sum>=p.minOrder,'Минимальная сумма '+p.minOrder+' сом');
 check(!p.usedBy.includes(uid),'Вы уже использовали этот промокод');
 check(p.usedCount<p.usageLimit,'Лимит промокода исчерпан');
 return Math.min(sum,p.type==='percent'?Math.floor(sum*p.value/100):p.value);
}
function rate(total){return total>=50000?10:total>=20000?7:5}
function canMove(o,u,uid,to){
 if(u.role==='guest')return uid===o.guestId&&o.status==='new'&&to==='cancelled';
 if(u.branchId!==o.branchId)return false;
 if(u.role==='admin')return (to==='cancelled'&&!['completed','cancelled'].includes(o.status))||
 (o.status==='new'&&to==='accepted')||(o.status==='ready'&&o.type!=='delivery'&&to==='completed');
 if(u.role==='kitchen')return (['new','accepted'].includes(o.status)&&to==='cooking')||
   (o.status==='cooking'&&to==='ready')||
   (o.status==='ready'&&['pickup','dineIn'].includes(o.type)&&to==='completed');
 return u.role==='courier'&&o.courierId===uid&&o.type==='delivery'&&typeof to==='string'&&({ready:'pickedUp',pickedUp:'onTheWay',onTheWay:'arrived',arrived:'completed'})[o.status]===to;
}
function cells(branch,table,start){
 check(Number.isSafeInteger(start)&&start%1800000===0,'Выберите получасовой интервал');
 return Array.from({length:4},(_,i)=>branch+'_'+table+'_'+(start+i*1800000));
}
function guestMessage(o){
 const delivery=o.type==='delivery', table=o.type==='dineIn';
 const text={
  new:'Заказ отправлен в кафе',
  accepted:'Кафе приняло ваш заказ',
  cooking:'Кухня готовит ваш заказ',
  ready:delivery?'Заказ готов и ждёт курьера':table?'Ваш заказ готов! Скоро подадим к столу №'+o.tableNo:'Ваш заказ готов! Заберите его на стойке',
  pickedUp:'Курьер забрал ваш заказ в кафе',
  onTheWay:'Курьер едет к вам',
  arrived:'Курьер уже у вас. Встретьте его, пожалуйста',
  completed:delivery?'Заказ доставлен. Приятного аппетита!':table?'Заказ подан к столу. Приятного аппетита!':'Заказ выдан. Приятного аппетита!',
  cancelled:'Заказ отменён'
 }[o.status];
 return text?'№'+o.number+' · '+text:null;
}
module.exports={guestMessage,check,price,promo,rate,canMove,cells};
