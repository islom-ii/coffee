'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {access,inviteStaff,authorized,proof}=require('./access');

function fixture(){
 const phone='+996700000001', uid='person';
 const auth={uid,token:{phone_number:phone,firebase:{sign_in_provider:'phone'},auth_time:Math.floor(Date.now()/1000)-20}};
 const store=new Map(),tokens=[];
 const tx={
   get:async id=>({data:()=>store.get(id)}),
   getAll:(...ids)=>Promise.all(ids.map(tx.get)),
   set:(id,value)=>store.set(id,{...store.get(id),...value}),
   update:(id,value)=>tx.set(id,value),
   create:(id,value)=>{assert.equal(store.has(id),false);store.set(id,value)},
   delete:id=>store.delete(id),
 };
 const db={doc:id=>id,collection:c=>({doc:id=>c+'/'+id}),runTransaction:fn=>fn(tx)};
 const admin={firestore:()=>db,auth:()=>({createCustomToken:async (id,claims)=>{tokens.push(claims);return 'test-token'}})};
 const call=(role,extra={})=>access(admin,{auth,data:{role,step:'begin',...extra}});
 return {phone,store,tokens,auth,db,call};
}
test('Only recent phone verification can start the PIN challenge',()=>{
 const {auth}=fixture();
 assert.throws(()=>proof(null,Date.now()));
 assert.throws(()=>proof(auth,Date.now()+310000));
 assert.equal(authorized(auth,{role:'guest'}),false);
 auth.token.firebase.sign_in_provider='custom';
 assert.throws(()=>proof(auth,Date.now()));
});
test('Guest must create a six-digit PIN, verify it on next login, and cannot reuse phone proof',async()=>{
 const {auth,store,tokens,call}=fixture();
 const opts={step:'finish',secret:'456789',create:true};
 assert.deepEqual(await call('guest'),{create:true});
 await assert.rejects(call('guest',{...opts,secret:'abc'}));
 await call('guest',opts);
 assert.equal(tokens.length,1);
 assert.equal(store.get('accountSecrets/person').secret,undefined);
 await assert.rejects(call('guest',opts),{code:'unauthenticated'});
 auth.token.auth_time++;
 assert.deepEqual(await call('guest'),{create:false});
 await assert.rejects(call('guest',{...opts,create:false,secret:'666666'}),{code:'permission-denied'});
 assert.equal(tokens.length,1);
 await call('guest',{...opts,create:false});
 assert.equal(tokens.length,2);
});
test('Separate staff roles require an invitation, matching nickname, password and branch',async()=>{
 for(const role of ['admin','kitchen','courier']){
   const {phone,store,tokens,auth,call}=fixture();
   const opts={step:'finish',secret:'test-only-passphrase',nick:'worker',create:true};
   await assert.rejects(call(role,opts));
   store.set('staffInvites/'+phone,{nick:'worker',role,branchId:'osh_center'});
   await assert.rejects(call(role,{...opts,nick:'wrong'}));
   assert.equal(tokens.length,0);
   await call(role,opts);
   assert.equal(store.has('staffInvites/'+phone),false);
   assert.equal(tokens[0].role,role);
   auth.token.auth_time++;
   await assert.rejects(call('guest'));
   await assert.rejects(call(role,{...opts,create:false,secret:'wrong-test-passphrase'}));
   await call(role,{...opts,create:false});
   const session={token:{...tokens[0],firebase:{sign_in_provider:'custom'}}};
   assert.equal(authorized(session,store.get('users/person')),true);
   assert.equal(authorized(session,{role,branchId:'other'}),false);
 }
});
test('Server throttles five failed attempts, kitchen cannot give access, admins cannot invite admins',async()=>{
 const {phone,db,store,call}=fixture();
 const invite={phone,nick:'worker',role:'courier'},actor={role:'admin',branchId:'a'};
 await assert.rejects(inviteStaff(db,{...actor,role:'kitchen'},invite));
 await assert.rejects(inviteStaff(db,actor,{...invite,role:'admin'}));
 await inviteStaff(db,actor,invite);
 store.set('accessAttempts/person',{failures:4,until:Date.now()+30000});
 await assert.rejects(call('courier',{step:'finish',nick:'other',secret:'test-password',create:true}),{code:'resource-exhausted'});
 await assert.rejects(call('courier'),{code:'resource-exhausted'});
});
