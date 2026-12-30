const test=require('node:test'),assert=require('node:assert/strict');
const {price,rate,promo,canMove,cells}=require('./domain');
const menu=require('./catalog.json'), dishes=new Map([['1',menu['dishes/1']]]);
test('Pizza option pricing and line separation',()=>{
 const rows=price([{id:'1',n:1,options:['s30','cheese','bacon']},{id:'1',n:2,options:['s25']}],dishes,new Set());
 assert.deepEqual(rows.map(r=>r.itemTotal),[830,1180]);
});
test('Unavailable item',()=>assert.throws(()=>price([{id:'1',n:1}],dishes,new Set(['1'])),/закончилось/));
test('One size required',()=>assert.throws(()=>price([{id:'1',n:1,options:['s30','s25']}],dishes,new Set())));
test('Two hours at 30 minute offsets',()=>{
 const a=cells('a',1,0);
 for(const n of [1,2,3,4])assert.equal(cells('a',1,n*1800000).some(x=>a.includes(x)),n<4);
});
test('Promotion validation',()=>{
 const p=menu['promoCodes/CAFE10'];
 assert.throws(()=>promo(p,400,'a',p.validTo),/истёк/);
 assert.throws(()=>promo(p,200,'a',0),/Минимальная/);
 assert.throws(()=>promo({...p,usedBy:['a']},400,'a',0),/уже/);
 assert.equal(promo(p,400,'a',0),40);
});
test('Branch and assignment',()=>{
 const o={branchId:'a',status:'ready',courierId:'driver',type:'delivery'};
 const c={role:'courier',branchId:'a'};
 assert.equal(canMove(o,c,'driver','pickedUp'),true);
 assert.equal(canMove(o,c,'other','pickedUp'),false);
 assert.equal(canMove(o,{...c,branchId:'b'},'driver','pickedUp'),false);
 assert.equal(canMove(o,c,'driver','completed'),false);
});
test('Kitchen may start immediately or after acceptance',()=>{
 const a={role:'kitchen',branchId:'a'};
 for(const status of ['new','accepted'])assert.equal(canMove({branchId:'a',status},a,'cook','cooking'),true);
});
test('Loyalty',()=>assert.deepEqual([0,19999,20000,49999,50000].map(rate),[5,5,7,7,10]));

test('Only the assigned courier can confirm pickup, travel, arrival and handover',()=>{
 const c={role:'courier',branchId:'a'};
 const o={type:'delivery',status:'ready',branchId:'a',courierId:'c'};
 for(const to of ['pickedUp','onTheWay','arrived','completed']){
  assert.equal(canMove(o,c,'c',to),true);
  assert.equal(canMove(o,c,'other',to),false);
  assert.equal(canMove({...o,type:'pickup'},c,'c',to),false);
  if(to!=='completed')assert.equal(canMove(o,c,'c','completed'),false);
  o.status=to;
  assert.equal(canMove(o,c,'c',to),false);
 }
});
test('Guest receives the right ready and arrival notices',()=>{
 const {guestMessage}=require('./domain');
 const ready={number:45,status:'ready',tableNo:7};
 assert.match(guestMessage({...ready,type:'delivery'}),/курьера/);
 assert.match(guestMessage({...ready,type:'dineIn'}),/столу №7/);
 assert.match(guestMessage({...ready,type:'pickup'}),/стойке/);
 assert.match(guestMessage({...ready,type:'delivery',status:'arrived'}),/Курьер уже у вас/);
});
