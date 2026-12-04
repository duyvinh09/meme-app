// Uses only a local Firestore Emulator. Start it with firestore.rules.
const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const admin = require('firebase-admin');
const {backfill} = require('./backfill-usernames');
const project = process.env.USERNAME_TEST_PROJECT || 'demo-meme-username';
assert.match(project, /^demo-[a-z0-9-]+$/);
const host = process.env.FIRESTORE_EMULATOR_HOST;
assert.match(host || '', /^127\.0\.0\.1:\d+$/);
const root = 'projects/' + project + '/databases/(default)/documents';
const prefix = randomUUID().slice(0, 8);
const a = prefix + 'A', b = prefix + 'B';
const name = prefix + 'duyvinh';
const next = prefix + 'new';
function token(uid) {
  const encode = value => Buffer.from(JSON.stringify(value)).toString('base64url');
  return encode({alg:'none',typ:'JWT'}) + '.' +
    encode({sub:uid,user_id:uid,aud:project,iss:'https://securetoken.google.com/'+project,
      iat:Math.floor(Date.now()/1000),exp:Math.floor(Date.now()/1000)+3600}) + '.';
}
function write(path, fields) {
  return {update:{name:root+'/'+path, fields:Object.fromEntries(
    Object.entries(fields).map(([k,v]) => [k,{stringValue:v}]))}};
}
async function commit(uid, writes) {
  const res = await fetch('http://'+host+'/v1/'+root+':commit',{
    method:'POST',headers:{Authorization:'Bearer '+(uid ? token(uid) : 'owner'),
      'Content-Type':'application/json'},body:JSON.stringify({writes})});
  if (!res.ok && res.status !== 403) throw Error(await res.text());
  return res.ok;
}
function assign(uid, input, old, displayName = 'Same display name') {
  const key = input.trim().toLowerCase();
  const writes = [write('users/'+uid,{username:key,name:displayName}),
    write('usernameClaims/u_'+key,{uid})];
  if (old) writes.push({delete:root+'/usernameClaims/u_'+old});
  return commit(uid,writes);
}
(async () => {
  admin.initializeApp({projectId: project});
  const db = admin.firestore();
  const readyUrl = 'http://' + host + '/v1/' + root + '/usernameClaims/ready';
  assert.equal((await fetch(readyUrl)).status, 404);
  assert.equal(await commit(a, [write('usernameClaims/ready', {complete: 'yes'})]), false);
  const legacyName = prefix + 'legacy';
  const collision = prefix + 'dupe';
  const legacyA = db.collection('users').doc(prefix + 'legacyA');
  const legacyB = db.collection('users').doc(prefix + 'legacyB');
  const legacyC = db.collection('users').doc(prefix + 'legacyC');
  await Promise.all([
    legacyA.set({username: ' ' + legacyName.toUpperCase() + ' ', name: 'Original'}),
    legacyB.set({username: collision.toUpperCase()}),
    legacyC.set({username: collision}),
  ]);
  assert.equal(await assign(a, name), false);
  await backfill(db);
  const readiness = await fetch(readyUrl);
  assert.equal(readiness.status, 200);
  assert.equal((await readiness.json()).fields.complete.booleanValue, true);
  assert.equal((await legacyA.get()).data().name, 'Original');
  assert.equal((await legacyA.get()).data().username, legacyName);
  assert.equal((await legacyB.get()).data().username, collision.toUpperCase());
  const claims = db.collection('usernameClaims');
  assert.equal((await claims.doc('u_' + legacyName).get()).data().uid, legacyA.id);
  assert.equal((await claims.doc('u_' + collision).get()).data().uid, null);
  await legacyA.update({username: legacyName.toUpperCase()});
  await backfill(db);
  assert.equal((await legacyA.get()).data().username, legacyName);
  assert.equal(await assign(a, legacyName), false);
  assert.equal(await assign(a, collision), false);
  assert(await assign(legacyC.id, prefix + 'resolved'));
  assert.equal(await commit(a, [
    write('users/'+a, {username:name.toUpperCase()}),
    write('usernameClaims/u_'+name.toUpperCase(), {uid:a}),
  ]), false);
  const results = await Promise.all([assign(a,' '+name.toUpperCase()+' '), assign(b,name)]);
  assert.equal(results.filter(Boolean).length,1);
  const [winner, loser] = results[0] ? [a,b] : [b,a];
  assert(await assign(loser,next));
  assert.equal(await assign(loser,name,next,'Unsaved profile draft'),false);
  const loserProfile = db.collection('users').doc(loser);
  assert.equal((await loserProfile.get()).data().name, 'Same display name');
  assert.equal(await commit(loser,[write('users/'+loser,{username:name})]),false);
  assert.equal(await commit(loser,[write('users/'+winner,{username:name,name:'Overwrite'})]),false);
  assert.equal(await commit(winner,[{delete:root+'/usernameClaims/u_'+name}]),false);
  assert(await assign(winner,next+'2',name));
  assert(await assign(loser,name,next,'Saved profile draft'));
  assert.equal((await loserProfile.get()).data().name, 'Saved profile draft');
  console.log('Passed: legacy backfill and collision, concurrent signup, normalized collision, duplicate display name, rename, direct-write protection and reuse.');
})().catch(error => {console.error(error);process.exitCode=1;})
  .finally(() => admin.apps[0]?.delete());
