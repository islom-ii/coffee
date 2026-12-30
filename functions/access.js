'use strict';
// Only a fresh Firebase phone sign-in can request the second factor.
// Never store PINs, staff passwords, OTPs or issued custom tokens.
const crypto=require('node:crypto');
const scrypt=require('node:util').promisify(crypto.scrypt);
const {HttpsError}=require('firebase-functions/v2/https');
const roles=['guest','admin','kitchen','courier'];
const phonePattern=/^\+[1-9]\d{7,14}$/;
const deny=()=>{throw new HttpsError('permission-denied','Проверьте роль, ник и код доступа')};
const expired=()=>{throw new HttpsError('unauthenticated','Подтвердите телефон заново')};
const locked=()=>{throw new HttpsError('resource-exhausted','Слишком много попыток. Повторите через 15 минут.')};
const nickname=s=>typeof s==='string'?s.trim().toLowerCase():'';
function validNick(s){return /^[a-z0-9._-]{3,32}$/.test(nickname(s))}
function validSecret(role,s){
 return typeof s==='string'&&(role==='guest'?/^\d{6}$/.test(s):s.length>=12&&s.length<=128&&s.trim().length>=12);
}
function proof(auth,now){
 const t=auth?.token;
 if(!auth?.uid||t?.firebase?.sign_in_provider!=='phone'||!phonePattern.test(t.phone_number)||
    !Number.isSafeInteger(t.auth_time)||now-t.auth_time*1000>300000)expired();
 return {uid:auth.uid,phone:t.phone_number,at:t.auth_time};
}
function authorized(auth,profile){
 const t=auth?.token;
 return !!profile&&roles.includes(profile.role)&&t?.firebase?.sign_in_provider==='custom'&&
 t.foodpoint===true&&t.role===profile.role&&(profile.role==='guest'||(!!profile.branchId&&t.branchId===profile.branchId));
}
function account(profile,invite,record,role){
 if(!roles.includes(role))deny();
 if(profile&&profile.role!=='guest'&&profile.role!==role)deny();
 if(role==='guest')return {role,branchId:null};
 if(profile?.role===role&&record?.role===role&&profile.branchId){
   return {role,branchId:profile.branchId,nick:record.nick};
 }
 if(invite?.role!==role||!invite.branchId||!validNick(invite.nick))deny();
 return {role,branchId:invite.branchId,nick:nickname(invite.nick)};
}
async function derive(secret,salt){
 return scrypt(secret,salt,32,{N:32768,r:8,p:3,maxmem:64*1024*1024});
}
async function inviteStaff(db,actor,input){
 const {role,phone}=input;
 const nick=nickname(input.nick);
 if(!actor.branchId||actor.role!=='admin'||!['kitchen','courier'].includes(role)||
   !phonePattern.test(phone)||!validNick(nick)||phone===actor.phone)deny();
 const target=db.collection('staffInvites').doc(phone);
 await db.runTransaction(async tx=>{
  const existing=(await tx.get(target)).data();
  if(existing)throw new HttpsError('already-exists','Номер уже приглашён');
  tx.create(target,{role,nick,branchId:actor.branchId});
 });
 return true;
}
async function access(admin,request){
 const now=Date.now(),{uid,phone,at}=proof(request.auth,now);
 const {role,nick,secret,step,create}=request.data||{};
 if(!['begin','finish'].includes(step))deny();
 const db=admin.firestore(), me=db.doc('users/'+uid), key=db.doc('accountSecrets/'+uid);
 const invite=db.doc('staffInvites/'+phone), gate=db.doc('accessAttempts/'+uid);
 const result=await db.runTransaction(async tx=>{
  const [p,i,k,g]=await tx.getAll(me,invite,key,gate);
  const profile=p.data(),record=k.data(), state=g.data()||{};
  if(state.usedAt>=at)expired();
  if(state.until>now&&state.failures>=5)locked();
  const target=account(profile,i.data(),record,role);
  if(profile&&profile.phone!==phone)deny();
  const first=record?.role!==role;
  if(step==='begin')return {create:first};
  if(first!==create||!validSecret(role,secret))deny();
  const salt=first?crypto.randomBytes(16).toString('hex'):record.salt;
  const hash=await derive(secret,salt);
  if((role!=='guest'&&nickname(nick)!==target.nick)||
     (!first&&!crypto.timingSafeEqual(hash,Buffer.from(record.hash,'hex')))){
   const failures=state.until>now?state.failures+1:1;
   tx.set(gate,{failures,until:now+900000},{merge:true});
   return {failures};
  }
  if(first){
   tx.set(key,{...target,salt,hash:hash.toString('hex')});
   if(role!=='guest')tx.delete(invite);
  }
  if(!profile)tx.create(me,{phone,name:target.nick||'Гость',role,branchId:target.branchId,totalSpent:0,bonusBalance:0,loyaltyLevel:'Bronze',fcmTokens:[]});
  else if(first&&role!=='guest')tx.update(me,{role,branchId:target.branchId,name:target.nick,fcmTokens:[]});
  tx.set(gate,{usedAt:at,failures:0,until:0});
  return {role,branchId:target.branchId};
 });
 if(result.failures){if(result.failures>=5)locked();deny()}
 if(step==='begin')return result;
 const token=await admin.auth().createCustomToken(uid,{foodpoint:true,role:result.role,branchId:result.branchId});
 return {token};
}
module.exports={access,inviteStaff,authorized,account,proof,validSecret};
