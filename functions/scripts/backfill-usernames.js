// Run with Admin credentials after installing the username rules. New claims
// stay locked until this scan completes. Only unambiguous usernames are changed.
const admin = require('firebase-admin');

async function backfill(db) {
  const claims = db.collection('usernameClaims');
  const users = db.collection('users');
  const ready = claims.doc('ready');
  const setupComplete = (await ready.get()).exists;
  const owners = new Map();
  for await (const doc of users.select('username', 'isDeleted').stream()) {
    const {username, isDeleted} = doc.data();
    if (isDeleted || typeof username !== 'string') continue;
    const key = username.trim().toLowerCase();
    if (!/^[a-z0-9._]{3,20}$/.test(key)) continue;
    owners.set(key, owners.has(key) ? null : {uid: doc.id, username});
  }
  let conflicts = 0;
  for (const [key, owner] of owners) {
    if (owner === null) conflicts++;
    if (setupComplete && (owner === null || owner.username === key)) continue;
    // A null owner reserves a legacy collision until the owners choose new names.
    await db.runTransaction(async tx => {
      const claim = claims.doc('u_' + key);
      if (setupComplete) {
        if ((await tx.get(claim)).data()?.uid !== owner.uid) return;
      } else if ((await tx.get(ready)).exists) {
        throw Error('Another scan has completed');
      }
      if (owner && owner.username !== key) {
        const profile = users.doc(owner.uid);
        const data = (await tx.get(profile)).data();
        if (data && !data.isDeleted && data.username === owner.username) {
          tx.update(profile, {username: key});
        }
      }
      if (!setupComplete) tx.set(claim, {uid: owner?.uid ?? null});
    });
  }
  if (!setupComplete) await ready.create({complete: true});
  console.log('Reserved names:', owners.size, 'Legacy collisions:', conflicts);
}

if (require.main === module) {
  const projectId = process.argv[2];
  if (!projectId) throw Error('Usage: node functions/scripts/backfill-usernames.js <project-id>');
  admin.initializeApp({projectId});
  backfill(admin.firestore()).catch(error => {
    console.error(error.message);
    process.exitCode = 1;
  });
}
module.exports = {backfill};
