'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const d=require('./dispatch');
const {canMove}=require('./domain');
const fixture={type:'delivery',address:'Тестовая, 5',latitude:40.51,longitude:72.79,details:'Вход 2'};
const order={...fixture,id:'demo',phone:'guest-phone',guestId:'g',number:12,branchId:'osh',zone:'Центр',createdAt:2,status:'ready',readyAt:5};

test('Reject missing, non-finite, malformed and out-of-area pins',()=>{
  for(const latitude of [undefined, null, '40', NaN, Infinity, 95]){
    assert.throws(()=>d.destination({...fixture,latitude},{}));
  }
  assert.throws(()=>d.destination(fixture,{latitude:41,longitude:73,deliveryRadiusKm:2}));
  assert.equal(d.destination(fixture,{...fixture,deliveryRadiusKm:2}).details,'Вход 2');
  assert.deepEqual(d.destination({...fixture,type:'pickup'},{}),{address:''});
});
test('Kitchen and calls have an explicit whitelist. No contact in push',()=>{
  const call=d.callFor(order);
  assert.deepEqual(call,{branchId:'osh',zone:'Центр',number:12,readyAt:5});
  const ticket=d.kitchenTicket(order);
  for(const field of ['phone','address','latitude','longitude','details','guestId','courierPhone'])assert(!Object.hasOwn(ticket,field));
  const events=d.events(order,{...order,status:'cooking'});
  assert.deepEqual(events.map(e=>e.role),['guest','courier']);
  assert(events.every(e=>!e.body.includes(order.address)&&!e.body.includes(order.phone)));
  assert.equal(d.events(order,order).length,0);
  assert.equal(d.kitchenTicket({...order,status:'pickedUp'}),null);
});
test('Assigned calls go only to that courier. Pickup and table never call couriers',()=>{
  const assigned={...order,courierId:'c'};
  const msg=d.events(assigned,{...assigned,status:'cooking'}).find(e=>e.role==='courier');
  assert.equal(msg.uid,'c');
  assert.equal(d.callFor(assigned),null);
  for(const type of ['pickup','dineIn']){
    const o={...order,type};
    assert.equal(d.callFor(o),null);
    assert.equal(d.events(o,{...o,status:'cooking'}).some(e=>e.role==='courier'),false);
    assert(canMove(o,{branchId:'osh',role:'kitchen'},'cook','completed'));
  }
  assert(!canMove(order,{branchId:'osh',role:'kitchen'},'cook','completed'));
});

// Offline integration: inject a conflict-detecting store and capture outgoing
// messages. No credentials, network or project are used in this test.
test('Order, kitchen, simultaneous claims, handover, staff filtering and guest push',async()=>{
  const docs=new Map(), sent=[];
  let revision=0, retries=0;
  const snapshot=(ref,data)=>({ref,id:ref.id,exists:data!==undefined,data:()=>structuredClone(data)});
  function collection(path,filters=[]){
    return {
      doc(id='demo'){
        const ref={id,path:path+'/'+id,get:async()=>snapshot(ref,docs.get(ref.path))};
        return ref;
      },
      where(field,op,value){return collection(path,[...filters,[field,value]])},
      async get(){return {docs:Array.from(docs).filter(([k,v])=>k.startsWith(path+'/')&&filters.every(([field,x])=>v[field]===x))
        .map(([k,v])=>snapshot(this.doc(k.split('/')[1]),v))}}
    };
  }
  const store={collection,async runTransaction(fn){
    for(;;){
      const readVersion=revision,stage=structuredClone(docs);
      const tx={
        get:async ref=>snapshot(ref,stage.get(ref.path)),
        getAll:(...refs)=>Promise.all(refs.map(r=>tx.get(r))),
        create(ref,v){assert(!stage.has(ref.path));stage.set(ref.path,v)},
        set(ref,v){stage.set(ref.path,v)},
        update(ref,v){
          const row=stage.get(ref.path);
          for(const [key,change] of Object.entries(v)){
            row[key]=change?.union?[...row[key],change.union]:change?.inc!==undefined?row[key]+change.inc:change;
          }
        },
        delete(ref){stage.delete(ref.path)}
      };
      const result=await fn(tx);
      if(readVersion!==revision){retries++;continue}
      revision++;
      docs.clear();for(const [k,v] of stage)docs.set(k,v);
      return result;
    }
  }};
  const fake={
    initializeApp(){},firestore:Object.assign(()=>store,{FieldValue:{arrayUnion:union=>({union}),increment:inc=>({inc})}}),
    messaging:()=>({sendEachForMulticast:async m=>{sent.push(m);return {responses:[{success:true}]}}})
  };
  const key=require.resolve('firebase-admin'),old=require.cache[key];
  require.cache[key]={id:key,filename:key,loaded:true,exports:fake};
  let action,changes;
  try{({action,changes}=require('./index'));}finally{if(old)require.cache[key]=old;else delete require.cache[key]}
  docs.set('branches/osh',{openAt:'00:00',closeAt:'24:00',tables:[],deliveryZones:[{name:'Центр',minOrder:1,price:50}]});
  docs.set('dishes/soup',{title:'Суп',price:150});
  for(const [id,role] of Object.entries({g:'guest',k:'kitchen',other:'kitchen',quiet:'courier',a:'courier',b:'courier',m:'admin'})){
    docs.set('users/'+id,{role,branchId:id==='other'?'other':'osh',name:id,phone:'phone-'+id,
      totalSpent:0,bonusBalance:0,fcmTokens:[id],notifySettings:{orders:id!=='quiet'}});
  }
  const submit=(uid,data)=>action.run({auth:{uid,token:{firebase:{sign_in_provider:'custom'},foodpoint:true,
      role:docs.get('users/'+uid).role,branchId:docs.get('users/'+uid).branchId}},data:{id:'demo',...data}});
  const read=()=>structuredClone(docs.get('orders/demo'));
  const fire=async(before,after)=>{
    sent.length=0;
    const ref=collection('orders').doc('demo');
    await changes.run({params:{collection:'orders',id:'demo'},data:{before:snapshot(ref,before),after:snapshot(ref,after)}});
    return sent.flatMap(m=>m.tokens).sort();
  };
  await submit('g',{...fixture,op:'order',branchId:'osh',lines:[{id:'soup',n:1}],zone:'Центр',payment:'cash',total:200,persons:1});
  assert.equal(docs.get('kitchenTickets/demo').status,'new');
  const start=read();
  assert.deepEqual(await fire(undefined,start),['g','k','m']);
  await assert.rejects(submit('other',{op:'move',to:'cooking'}));
  await submit('k',{op:'move',to:'cooking'});
  await assert.rejects(submit('a',{op:'claim'}));
  const cooking=read();
  await submit('k',{op:'move',to:'ready'});
  const ready=read();
  assert.deepEqual(await fire(cooking,ready),['a','b','g']);
  assert(sent.some(m=>m.data.route==='calls'&&m.apns.payload.aps.sound==='default'));
  assert.equal(docs.get('deliveryCalls/demo').zone,'Центр');
  const results=await Promise.allSettled(['a','b'].map(uid=>submit(uid,{op:'claim'})));
  assert.equal(results.filter(r=>r.status==='fulfilled').length,1);
  assert.equal(retries,1);
  assert.equal(docs.has('deliveryCalls/demo'),false);
  assert.equal(read().details,'Вход 2');
  assert.deepEqual(await fire(cooking,ready),['g']); // old call must not fan out again
  const courier=read().courierId;
  await assert.rejects(submit(courier==='a'?'b':'a',{op:'move',to:'pickedUp'}));
  for(const to of ['pickedUp','onTheWay','arrived','completed'])await submit(courier,{op:'move',to});
  assert.equal(docs.has('kitchenTickets/demo'),false);
  assert.equal(docs.get('users/g').bonusBalance,10);
  await assert.rejects(submit(courier,{op:'move',to:'completed'}));
});
