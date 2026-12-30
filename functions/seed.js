// Explicit development-only bootstrap. Create semantics prevent overwriting edits.
const admin=require('firebase-admin');
const fixtures=require('./catalog.json');
if(!process.env.FOODPOINT_DEV_PROJECT || process.argv[2]!==process.env.FOODPOINT_DEV_PROJECT)
 throw Error('Specify the development project twice');
admin.initializeApp({projectId:process.argv[2]});
const db=admin.firestore();
async function main(){
 for(const [path,value] of Object.entries(fixtures)){
  try{await db.doc(path).create(value);}catch(e){if(e.code!==6)throw e;}
 }
}
main().catch(e=>{console.error(e.message);process.exitCode=1});
