'use strict';
const {check,guestMessage}=require('./domain');

function coordinates(input){
  const {latitude,longitude}=input;
  if (!Number.isFinite(latitude)||!Number.isFinite(longitude)||
      Math.abs(latitude)>85||Math.abs(longitude)>180||(!latitude&&!longitude)) return null;
  return {latitude,longitude};
}

function destination(input,branch){
  if(input.type!=='delivery') return {address:''};
  const location=coordinates(input);
  const address=typeof input.address==='string'?input.address.trim():'';
  const details=typeof input.details==='string'?input.details.trim():'';
  check(location&&address.length>=4&&address.length<=200&&details.length<=120,
    'Укажите адрес и подтвердите точку входа на карте');
  const origin=coordinates(branch);
  if(origin && Number.isFinite(branch.deliveryRadiusKm) && branch.deliveryRadiusKm>0){
    const rad=x=>x*Math.PI/180;
    const half=x=>Math.sin(rad(x)/2)**2;
    const a=half(location.latitude-origin.latitude)+Math.cos(rad(origin.latitude))*
      Math.cos(rad(location.latitude))*half(location.longitude-origin.longitude);
    check(12742*Math.asin(Math.sqrt(Math.min(1,a)))<=branch.deliveryRadiusKm,
      'Точка вне зоны доставки кафе');
  }
  return {...location,address,details,origin};
}

// Separate documents avoid exposing a guest's address or phone in staff feeds.
function kitchenTicket(o){
  if(!['new','accepted','cooking','ready'].includes(o.status)) return null;
  const keys=['branchId','number','type','tableNo','items','status','comment','persons',
    'scheduledAt','createdAt','acceptedAt','readyAt','payment','total'];
  return {...Object.fromEntries(keys.filter(k=>o[k]!==undefined).map(k=>[k,o[k]])),
    courierAssigned:Boolean(o.courierId)};
}

function callFor(o){
  if(o.type!=='delivery'||o.status!=='ready'||o.courierId)return null;
  return {branchId:o.branchId,number:o.number,zone:o.zone||'',readyAt:o.readyAt??o.createdAt};
}

// Must be called inside the same transaction that changes the source order.
function project(tx,ref,id,order){
  const ticket=kitchenTicket(order),call=callFor(order);
  const kitchen=ref('kitchenTickets',id),dispatch=ref('deliveryCalls',id);
  if(ticket)tx.set(kitchen,ticket);else tx.delete(kitchen);
  if(call)tx.set(dispatch,call);else tx.delete(dispatch);
}

function claim(order,courier,uid){
  check(courier.role==='courier'&&order.branchId===courier.branchId&&callFor(order),
    'Заказ уже забрали или он недоступен');
  return {courierId:uid,courier:courier.name||'Курьер',courierPhone:courier.phone||null};
}

function events(o,previous){
  const messages=[];
  const send=(role,uid,body,route='orders')=>messages.push({role,uid,body,route});
  if(!previous){
    send('admin',null,'Новый заказ №'+o.number+' · '+o.total+' сом');
    send('kitchen',null,'Новый заказ №'+o.number+' · '+({dineIn:'Стол №'+o.tableNo,delivery:'Доставка',pickup:'Самовывоз'})[o.type]);
  }
  if(o.status!==previous?.status){
    const text=guestMessage(o);
    if(text)send('guest',o.guestId,text);
  }
  if(o.type==='delivery'){
    const ready=o.status==='ready',changed=o.courierId!==previous?.courierId;
    if(ready && !o.courierId && !callFor(previous||{})){
      send('courier',null,'Новая доставка №'+o.number+' · заказ готов, примите вызов','calls');
    }else if(o.courierId&&(changed||(ready&&previous?.status!=='ready'))){
      send('courier',o.courierId,ready?'Заказ №'+o.number+' готов. Заберите его в кафе':'Вам назначена доставка №'+o.number);
    }else if(o.courierId&&o.status==='cancelled'&&o.status!==previous?.status){
      send('courier',o.courierId,'Доставка №'+o.number+' отменена');
    }
  }
  return messages;
}
module.exports={coordinates,destination,kitchenTicket,callFor,claim,project,events};
