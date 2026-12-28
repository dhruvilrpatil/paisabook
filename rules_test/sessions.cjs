// Milestones 2 and 3: cases beyond Appendix A. Runs against emulators only.
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  Bytes,
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDocFromServer,
  getDocsFromServer,
  limit,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  setLogLevel,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
} = require('firebase/firestore');
const fs = require('node:fs');
const assert = require('node:assert/strict');
setLogLevel('silent');

let env;
let passed = 0;
const failures = [];
async function check(name, action) {
  try {
    await action();
    passed++;
    console.log('ok   ' + name);
  } catch (error) {
    failures.push(name);
    console.log('FAIL ' + name + ': ' + error.message);
  }
}
const allow = (name, action) => check(name, () => assertSucceeds(action()));
const deny = (name, action) => check(name, () => assertFails(action()));

async function run() {
  const [host, port] = process.env.FIRESTORE_EMULATOR_HOST.split(':');
  assert.ok(['localhost', '127.0.0.1'].includes(host), 'emulator must be local');
  env = await initializeTestEnvironment({
    projectId: 'demo-paisabook',
    firestore: { host, port: Number(port), rules: fs.readFileSync('firestore.rules', 'utf8') },
  });
  await env.clearFirestore();

  const as = (uid, verified = true) =>
    env.authenticatedContext(uid, { email_verified: verified }).firestore();
  const now = serverTimestamp();
  const audit = (uid) => ({ updated_by: uid, updated_at: now });
  const id = (n) => n.toString(16).padStart(32, '0');
  const ledger = (db, l) => doc(db, 'ledgers', l);
  const member = (db, l, uid) => doc(db, 'memberships', l + '_' + uid);
  const ticket = (db, uid) => doc(db, 'inviteAttempts', uid);
  const head = (db, l) => doc(db, 'inviteHeads', l);
  const code = (db, c) => doc(db, 'inviteCodes', c);
  const seed = (action) => env.withSecurityRulesDisabled((ctx) => action(ctx.firestore()));
  const ago = (seconds) => Timestamp.fromMillis(Date.now() - seconds * 1000);

  const bookData = (uid, kind = 'group') => ({
    owner_uid: uid,
    kind,
    name: 'Trip',
    currency: 'INR',
    archived: false,
    created_at: now,
    ...audit(uid),
  });
  const memberData = (uid, l, role = 'viewer') => ({
    ledger_id: l,
    uid,
    role,
    active: true,
    joined_at: now,
    ...audit(uid),
  });
  const createBook = (db, uid, l, kind) =>
    runTransaction(db, async (tx) => {
      tx.set(ledger(db, l), bookData(uid, kind));
      tx.set(member(db, l, uid), memberData(uid, l, 'admin'));
    });
  const bind = (db, uid, c) => setDoc(ticket(db, uid), { code: c, at: now });
  const issue = (db, uid, l, c, expected, hours = 24) =>
    runTransaction(db, async (tx) => {
      const before = await tx.get(head(db, l));
      if ((before.data()?.code ?? '') !== expected) throw new Error('replaced elsewhere');
      tx.set(code(db, c), { ledger_id: l, created_by: uid, created_at: now, ttl_hours: hours });
      tx.set(head(db, l), { code: c, ttl_hours: hours, ...audit(uid) });
    });
  const join = (db, uid, l) => setDoc(member(db, l, uid), memberData(uid, l));
  const setMember = (db, by, l, uid, role, active = true) =>
    updateDoc(member(db, l, uid), { role, active, ...audit(by) });
  const cool = (uid) => seed((db) => updateDoc(ticket(db, uid), { at: ago(61) }));
  const mine = (db, uid) =>
    getDocsFromServer(query(collection(db, 'memberships'), where('uid', '==', uid)));
  const roster = (db, l) =>
    getDocsFromServer(query(collection(db, 'memberships'), where('ledger_id', '==', l)));

  const G = id(1);
  const P = id(2);
  const X = id(3);
  const own = as('owner');
  const own2 = as('owner'); // the same owner on a second device
  const other = as('other');

  // --- Milestone 2: accounts and books
  await deny('unverified user cannot create a book', () => createBook(as('new', false), 'new', id(9)));
  await allow('the same user can after verifying', () => createBook(as('new'), 'new', id(9)));
  await allow('owner creates a group', () => createBook(own, 'owner', G, 'group'));
  await allow('owner creates a personal book', () => createBook(own, 'owner', P, 'personal'));
  await allow('an unrelated owner creates a group', () => createBook(other, 'other', X, 'group'));
  await deny('creating the same ID again', () => createBook(own, 'owner', G, 'group'));
  await deny('taking over another ID', () => createBook(other, 'other', G, 'group'));
  await deny('a batch with only the ledger', () =>
    writeBatch(own).set(ledger(own, id(4)), bookData('owner')).commit());
  await deny('a batch with only the membership', () =>
    writeBatch(own).set(member(own, id(4), 'owner'), memberData('owner', id(4), 'admin')).commit());
  await deny('a book for someone else', () =>
    writeBatch(own)
      .set(ledger(own, id(4)), bookData('other'))
      .set(member(own, id(4), 'other'), memberData('other', id(4), 'admin'))
      .commit());
  await check('a denied batch leaves nothing behind', () =>
    seed(async (db) => assert.equal((await getDocFromServer(ledger(db, id(4)))).exists(), false)));
  await check('discovery returns only my books', async () => {
    const ids = (await mine(own, 'owner')).docs.map((d) => d.data().ledger_id).sort();
    assert.deepEqual(ids, [G, P]);
  });
  await deny('discovering another user', () => mine(own, 'other'));
  await deny('discovery without a filter', () => getDocsFromServer(collection(own, 'memberships')));
  await deny('discovery when unverified', () => mine(as('owner', false), 'owner'));
  await deny('an unrelated owner reads a group', () => getDocFromServer(ledger(other, G)));
  await deny('an unrelated owner reads a personal book', () => getDocFromServer(ledger(other, P)));
  await allow('owner loads the roster', () => roster(own, G));
  await deny('an unrelated owner loads the roster', () => roster(other, G));
  await allow('rename', () => updateDoc(ledger(own, G), { name: 'Trip 2', ...audit('owner') }));
  await deny('rename to nothing', () => updateDoc(ledger(own, G), { name: '', ...audit('owner') }));
  await deny('rename to 81 characters', () =>
    updateDoc(ledger(own, G), { name: 'x'.repeat(81), ...audit('owner') }));
  for (const [field, value] of [
    ['owner_uid', 'other'],
    ['kind', 'personal'],
    ['currency', 'USD'],
    ['created_at', now],
  ]) {
    await deny('changing ' + field, () =>
      updateDoc(ledger(own, G), { [field]: value, ...audit('owner') }));
  }
  await deny('deleting a book', () => deleteDoc(ledger(own, G)));
  await deny('adding someone to a personal book', () =>
    setDoc(member(own, P, 'other'), { ...memberData('other', P), ...audit('owner') }));
  await deny('adding someone to a group directly', () =>
    setDoc(member(own, G, 'other'), { ...memberData('other', G), ...audit('owner') }));

  // --- Milestone 3: invitations
  const A = 'AAAA2222';
  const B = 'BBBB3333';
  const C = 'CCCC4444';
  const D = 'DDDD5555';
  await bind(own, 'owner', A);
  await bind(other, 'other', A);
  await check('two groups reserve one code at once: exactly one wins', async () => {
    const results = await Promise.allSettled([
      issue(own, 'owner', G, A, ''),
      issue(other, 'other', X, A, ''),
    ]);
    assert.equal(results.filter((r) => r.status === 'fulfilled').length, 1);
    await seed(async (db) => {
      const reserved = (await getDocFromServer(code(db, A))).data().ledger_id;
      const heads = await Promise.all([G, X].map((l) => getDocFromServer(head(db, l))));
      const pointing = heads.map((h, i) => (h.data()?.code === A ? [G, X][i] : null)).filter(Boolean);
      assert.deepEqual(pointing, [reserved]);
    });
  });
  // Continue from a known state whichever side won.
  await seed(async (db) => {
    await deleteDoc(head(db, G));
    await deleteDoc(head(db, X));
  });

  await cool('owner');
  await bind(own, 'owner', B);
  await allow('owner issues a code', () => issue(own, 'owner', G, B, ''));
  await cool('owner');
  await bind(own, 'owner', C);
  await check('two devices replace a code at once: one code stays current', async () => {
    const results = await Promise.allSettled([
      issue(own, 'owner', G, C, B),
      issue(own2, 'owner', G, C, B),
    ]);
    assert.equal(results.filter((r) => r.status === 'fulfilled').length, 1);
    assert.equal((await getDocFromServer(head(own, G))).data().code, C);
  });
  await cool('owner');
  await bind(own2, 'owner', D);
  await check('a device with an old screen cannot replace a newer code', () =>
    assert.rejects(issue(own2, 'owner', G, D, B), /replaced elsewhere/));

  const guest = as('guest');
  await deny('ticket and lookup-free join in one batch', () =>
    writeBatch(guest)
      .set(ticket(guest, 'guest'), { code: C, at: now })
      .set(member(guest, G, 'guest'), memberData('guest', G))
      .commit());
  await deny('ticket and join in one transaction', () =>
    runTransaction(guest, async (tx) => {
      tx.set(ticket(guest, 'guest'), { code: C, at: now });
      tx.set(member(guest, G, 'guest'), memberData('guest', G));
    }));
  await allow('ticket', () => bind(guest, 'guest', C));
  await deny('second candidate inside the cooldown', () => bind(guest, 'guest', B));
  await deny('the same candidate again inside the cooldown', () => bind(guest, 'guest', C));
  await allow('lookup', () => getDocFromServer(code(guest, C)));
  await deny('lookup of another code', () => getDocFromServer(code(guest, B)));
  await deny('joining as an editor', () =>
    setDoc(member(guest, G, 'guest'), memberData('guest', G, 'editor')));
  await deny('raising my own role while joining', () =>
    writeBatch(guest)
      .set(member(guest, G, 'guest'), memberData('guest', G))
      .update(member(guest, G, 'guest'), { role: 'editor', ...audit('guest') })
      .commit());
  await allow('joining as a viewer', () => join(guest, 'guest', G));
  await deny('joining twice', () => join(guest, 'guest', G));

  await check('a promotion racing a repeated join never lowers or lifts access', async () => {
    const results = await Promise.allSettled([
      setMember(own, 'owner', G, 'guest', 'editor'),
      join(guest, 'guest', G),
    ]);
    assert.deepEqual(results.map((r) => r.status), ['fulfilled', 'rejected']);
    assert.equal((await getDocFromServer(member(guest, G, 'guest'))).data().role, 'editor');
  });

  await allow('suspend', () => setMember(own, 'owner', G, 'guest', 'editor', false));
  await deny('suspended: read the book', () => getDocFromServer(ledger(guest, G)));
  await deny('suspended: rejoin with a working ticket', () => join(guest, 'guest', G));
  await cool('guest');
  await bind(guest, 'guest', C);
  await deny('suspended: rejoin with a fresh ticket', () => join(guest, 'guest', G));
  await deny('suspended: restore myself', () => setMember(guest, 'guest', G, 'guest', 'viewer'));
  await deny('suspended: delete my membership to start over', () => deleteDoc(member(guest, G, 'guest')));
  await check('suspended: sees only their own status', async () => {
    const docs = (await mine(guest, 'guest')).docs;
    assert.deepEqual(docs.map((d) => d.data().active), [false]);
  });
  await allow('restore as viewer', () => setMember(own, 'owner', G, 'guest', 'viewer'));
  await allow('restored: read the book', () => getDocFromServer(ledger(guest, G)));

  const late = as('late');
  await bind(late, 'late', C);
  const expire = (seconds) =>
    seed((db) => updateDoc(code(db, C), { created_at: ago(24 * 3600 - seconds) }));
  // Plain reads share one long-lived stream, and Rules see the time that stream
  // was opened. Transaction reads and writes see the current time. The app looks
  // codes up in a transaction for this reason.
  const lookup = (db) => runTransaction(db, (tx) => tx.get(code(db, C)));
  await expire(20);
  await allow('20 seconds before expiry: lookup', () => lookup(late));
  await expire(0);
  await deny('at expiry: lookup', () => lookup(late));
  await deny('at expiry: plain read on a new connection', () =>
    getDocFromServer(code(as('late'), C)));
  await deny('at expiry: join', () => join(late, 'late', G));
  await expire(3600);
  await seed((db) => updateDoc(ticket(db, 'late'), { at: ago(121) }));
  await deny('ticket older than 120 seconds: lookup', () => lookup(late));
  await seed((db) => updateDoc(ticket(db, 'late'), { at: ago(100) }));
  await allow('ticket 100 seconds old: lookup', () => lookup(late));

  await check('archive with a live code clears it in the same change', () =>
    runTransaction(own, async (tx) => {
      tx.set(head(own, G), { code: '', ttl_hours: 0, ...audit('owner') });
      tx.update(ledger(own, G), { archived: true, ...audit('owner') });
    }));
  await deny('archived: join', () => join(late, 'late', G));
  await deny('archived: change a role', () => setMember(own, 'owner', G, 'guest', 'editor'));
  await deny('archived: new code', () => issue(own, 'owner', G, D, ''));
  await allow('archived: members still read', () => getDocFromServer(ledger(guest, G)));
  await allow('reopen', () => updateDoc(ledger(own, G), { archived: false, ...audit('owner') }));
  await deny('reopened: the old code stays dead', () => join(late, 'late', G));
  await check('reopened: no code is current', async () =>
    assert.equal((await getDocFromServer(head(own, G))).data().code, ''));

  // --- The whole access matrix, for every kind of user
  await cool('owner');
  await bind(own, 'owner', D);
  await issue(own, 'owner', G, D, '');
  await seed(async (db) => {
    for (const [uid, role, active] of [
      ['ed', 'editor', true],
      ['vi', 'viewer', true],
      ['su', 'editor', false],
    ]) {
      await setDoc(member(db, G, uid), { ...memberData(uid, G, role), active });
    }
  });
  // -------------------------------------------- The place of an entry
  let m = 5000;
  const place = { lat_e6: 15299326, lng_e6: 74123996, accuracy_m: 12 };
  const entry = (db, uid, changes = {}, e = id(m++)) =>
    setDoc(doc(db, 'ledgers', G, 'events', e), {
      entry_id: e,
      base_id: '',
      kind: 'create',
      patch: {
        money: { direction: 'debit', amount_minor: 100 },
        category: 'Food',
        payment_mode: 'cash',
        note: '',
        occurred_at: ago(5),
        ...changes,
      },
      created_by: uid,
      ...audit(uid),
    });
  const root = id(m++);
  await allow('place: together with a new entry', () => entry(own, 'owner', { place }, root));
  await allow('place: an entry needs none', () => entry(own, 'owner'));
  await allow('place: members see it', async () => {
    const seen = await getDocFromServer(doc(own, 'ledgers', G, 'events', root));
    assert.deepEqual(seen.data().patch.place, place);
  });
  for (const [name, edge] of [
    ['the poles and the date line', { lat_e6: -90000000, lng_e6: 180000000, accuracy_m: 0 }],
    ['the other ends', { lat_e6: 90000000, lng_e6: -180000000, accuracy_m: 100000 }],
  ]) {
    await allow('place: ' + name, () => entry(own, 'owner', { place: edge }));
  }
  for (const wrong of [
    null,
    'Goa',
    [15.299326, 74.123996],
    {},
    { lat_e6: 1, lng_e6: 1 },
    { ...place, name: 'Home' },
    { ...place, lat_e6: 90000001 },
    { ...place, lng_e6: -180000001 },
    { ...place, accuracy_m: -1 },
    { ...place, accuracy_m: 100001 },
    { ...place, lat_e6: 15.299326 },
    { ...place, lng_e6: '74123996' },
  ]) {
    await deny('place: ' + JSON.stringify(wrong), () => entry(own, 'owner', { place: wrong }));
  }
  const later = (db, uid, patch, kind = 'edit', e = id(m++)) =>
    setDoc(doc(db, 'ledgers', G, 'events', e), {
      entry_id: root,
      base_id: root,
      kind,
      patch,
      created_by: 'owner',
      ...audit(uid),
    });
  await allow('place: found a moment later', () => later(own, 'owner', { place }));
  await deny('place: found later, but wrong', () =>
    later(own, 'owner', { place: { ...place, lat_e6: 99999999 } }));
  await deny('place: while deleting', () => later(own, 'owner', { place }, 'delete'));

  // ---------------------------------------------------- The photo of a book
  const setPhoto = (db, uid, photo) => updateDoc(ledger(db, G), { photo, ...audit(uid) });
  const bytes = (size) => Bytes.fromUint8Array(new Uint8Array(size).fill(7));
  await allow('photo: one that comes with the app', () => setPhoto(own, 'owner', 'beach'));
  await allow('photo: an own one of 32 KB', () => setPhoto(own, 'owner', bytes(32768)));
  await deny('photo: one byte more', () => setPhoto(own, 'owner', bytes(32769)));
  await deny('photo: nothing in it', () => setPhoto(own, 'owner', bytes(0)));
  for (const wrong of ['', 'Beach', '../beach', 'a'.repeat(21), 7, true, null, ['beach'], { a: 1 }]) {
    await deny('photo: ' + JSON.stringify(wrong), () => setPhoto(own, 'owner', wrong));
  }
  await deny('photo: together with a field nobody knows', () =>
    updateDoc(ledger(own, G), { photo: 'beach', cover: 'beach', ...audit('owner') }));
  await deny('photo: without saying who', () => updateDoc(ledger(own, G), { photo: 'beach' }));
  await allow('photo: members see it', async () => {
    const seen = await getDocFromServer(ledger(as('vi'), G));
    assert.equal(seen.data().photo.toUint8Array().length, 32768);
    return seen;
  });
  await allow('photo: the name stays when it changes', async () => {
    const before = (await getDocFromServer(ledger(own, G))).data();
    await setPhoto(own, 'owner', 'city');
    const after = (await getDocFromServer(ledger(own, G))).data();
    assert.equal(after.photo, 'city');
    for (const field of ['name', 'kind', 'archived', 'owner_uid', 'currency']) {
      assert.equal(after[field], before[field]);
    }
  });
  await allow('photo: taken away', () => setPhoto(own, 'owner', deleteField()));
  await allow('photo: rename without one', () =>
    updateDoc(ledger(own, G), { name: 'Trip', ...audit('owner') }));

  // --- Names and pictures of members
  const person = (db, l, uid) => doc(db, 'ledgers', l, 'people', uid);
  const personData = (uid, more = {}) => ({
    name: uid + '@example.test',
    avatar: 'glasses',
    ...audit(uid),
    ...more,
  });
  const introduce = (more) => setDoc(person(own, G, 'owner'), personData('owner', more));
  await allow('name: 80 letters, without a picture', () =>
    introduce({ name: 'य'.repeat(80), avatar: '' }));
  for (const [what, more] of Object.entries({
    'an empty name': { name: '' },
    '81 letters': { name: 'x'.repeat(81) },
    'a number as the name': { name: 7 },
    'a link as the picture': { avatar: 'https://example.test/x.png' },
    'something else beside it': { role: 'admin' },
    'the name of another writer': { updated_by: 'other' },
    'an old time': { updated_at: ago(60) },
  })) {
    await deny('name: ' + what, () => introduce(more));
  }
  await deny('name: no picture field', () =>
    setDoc(person(own, G, 'owner'), { name: 'Asha', ...audit('owner') }));
  await deny('name: into a book of others', () =>
    setDoc(person(other, G, 'other'), personData('other')));
  await deny('name: into a book that does not exist', () =>
    setDoc(person(own, id(77), 'owner'), personData('owner')));

  // --- What somebody arranged for themselves in a book
  const settings = (db, uid, l = G) => doc(db, 'profiles', uid, 'books', l);
  const settingsData = (uid, more = {}) => ({ settings: '{"v":1}', ...audit(uid), ...more });
  await allow('own settings: written', () => setDoc(settings(own, 'owner'), settingsData('owner')));
  await allow('own settings: 100000 letters', () =>
    setDoc(settings(own, 'owner'), settingsData('owner', { settings: 'य'.repeat(100000) })));
  for (const [what, more] of Object.entries({
    'one letter more': { settings: 'x'.repeat(100001) },
    'no text': { settings: { v: 1 } },
    'something else beside it': { limit: 5 },
    'the name of another writer': { updated_by: 'other' },
    'an old time': { updated_at: ago(60) },
  })) {
    await deny('own settings: ' + what, () => setDoc(settings(own, 'owner'), settingsData('owner', more)));
  }
  await deny('own settings: for a book of others', () =>
    setDoc(settings(other, 'other'), settingsData('other')));
  await deny('own settings: in the profile of somebody else', () =>
    setDoc(settings(own, 'other', G), settingsData('owner')));

  // --- How long a code may work
  for (const [hours, expected] of [
    [168, allow],
    [720, allow],
    [1440, allow],
    [2160, deny],
    [0, deny],
    [720.5, deny],
  ]) {
    const next = 'L' + 'ABCDEFGHJK'[passed % 10] + 'ABCDEFGHJK'[hours % 10 | 0] + 'QRST' + 'ABCDEFGHJK'[(hours / 100) % 10 | 0];
    const current = (await getDocFromServer(head(own, G))).data()?.code ?? '';
    await cool('owner');
    await bind(own, 'owner', next);
    await expected('a code for ' + hours + ' hours', () =>
      issue(own, 'owner', G, next, current, hours));
  }
  await cool('owner');
  await seed((db) => updateDoc(ticket(db, 'owner'), { code: D, at: ago(1) }));
  await seed((db) => setDoc(head(db, G), { code: D, ttl_hours: 24, updated_by: 'owner', updated_at: now }));

  // --- Erasing an account: its books go for good, and it leaves the books of others
  {
    const B = id(40);
    const O = id(41);
    const E1 = 'ERASE234';
    const E2 = 'ERASE567';
    const boss = as('boss');
    const pal = as('pal');
    const mate = as('mate');
    const sus = as('sus');
    const odd = as('odd');
    const namesOf = (db, l) => collection(db, 'ledgers', l, 'people');
    const eventsOf = (db, l) => collection(db, 'ledgers', l, 'events');
    const eventAt = (db, l, e) => doc(db, 'ledgers', l, 'events', id(e));
    const codesOf = (db, l) => query(collection(db, 'inviteCodes'), where('ledger_id', '==', l));
    const note = (db, uid, l, e) =>
      setDoc(eventAt(db, l, e), {
        entry_id: id(e),
        base_id: '',
        kind: 'create',
        patch: {
          money: { direction: 'debit', amount_minor: 100 },
          category: 'Food',
          payment_mode: 'cash',
          note: '',
          occurred_at: ago(5),
        },
        created_by: uid,
        ...audit(uid),
      });
    const remove = (db, refs) =>
      runTransaction(db, async (tx) => {
        for (const ref of refs) tx.delete(ref);
      });
    const revoked = (uid) => ({ code: '', ttl_hours: 0, ...audit(uid) });
    // Turning the code off and closing the book for good belong together.
    const startErasing = (db, uid, l, more = {}) =>
      runTransaction(db, async (tx) => {
        const now = await tx.get(head(db, l));
        if (now.exists()) tx.set(head(db, l), revoked(uid));
        tx.update(ledger(db, l), { archived: true, erasing: true, ...audit(uid), ...more });
      });

    await createBook(boss, 'boss', B, 'group');
    await bind(boss, 'boss', E1);
    await issue(boss, 'boss', B, E1, '');
    for (const [db, uid] of [[pal, 'pal'], [mate, 'mate'], [sus, 'sus']]) {
      await bind(db, uid, E1);
      await join(db, uid, B);
      await setDoc(person(db, B, uid), personData(uid));
    }
    await setDoc(person(boss, B, 'boss'), personData('boss'));
    await setMember(boss, 'boss', B, 'mate', 'editor');
    await setMember(boss, 'boss', B, 'sus', 'viewer', false);
    for (let e = 500; e < 545; e++) await note(e % 2 ? boss : mate, e % 2 ? 'boss' : 'mate', B, e);

    // Whatever works on a book that is used would let its owner rewrite history.
    const cutting = {
      'an entry': () => remove(boss, [eventAt(boss, B, 500)]),
      'the membership of somebody': () => remove(boss, [member(boss, B, 'pal')]),
      'the own membership': () => remove(boss, [member(boss, B, 'boss')]),
      'the name of somebody': () => remove(boss, [person(boss, B, 'pal')]),
      'the pointer to the code': () => remove(boss, [head(boss, B)]),
      'a code': () => remove(boss, [code(boss, E1)]),
      'the list of codes': () => getDocsFromServer(codesOf(boss, B)),
      'the book': () => remove(boss, [ledger(boss, B), member(boss, B, 'boss'), head(boss, B)]),
    };
    for (const [what, cut] of Object.entries(cutting)) await deny('in use: ' + what, cut);
    await runTransaction(boss, async (tx) => {
      tx.set(head(boss, B), revoked('boss'));
      tx.update(ledger(boss, B), { archived: true, ...audit('boss') });
    });
    for (const [what, cut] of Object.entries(cutting)) await deny('only archived: ' + what, cut);
    await updateDoc(ledger(boss, B), { archived: false, ...audit('boss') });

    await cool('boss');
    await bind(boss, 'boss', E2);
    await issue(boss, 'boss', B, E2, '');
    await deny('erasing: while a code still works', () =>
      updateDoc(ledger(boss, B), { archived: true, erasing: true, ...audit('boss') }));
    await deny('erasing: without closing the book', () =>
      startErasing(boss, 'boss', B, { archived: false }));
    for (const wrong of [false, 1, 'yes', null]) {
      await deny('erasing: marked with ' + wrong, () =>
        startErasing(boss, 'boss', B, { erasing: wrong }));
    }
    for (const [db, uid] of [[pal, 'pal'], [mate, 'mate'], [sus, 'sus'], [odd, 'odd']]) {
      await deny('erasing: started by ' + uid, () =>
        updateDoc(ledger(db, B), { archived: true, erasing: true, ...audit(uid) }));
    }
    await deny('a new book that is being erased', () =>
      writeBatch(odd)
        .set(ledger(odd, id(42)), { ...bookData('odd'), archived: true, erasing: true })
        .set(member(odd, id(42), 'odd'), memberData('odd', id(42), 'admin'))
        .commit());
    await allow('erasing: started by the owner', () => startErasing(boss, 'boss', B));

    await deny('erasing: cannot be taken back', () =>
      updateDoc(ledger(boss, B), { erasing: deleteField(), ...audit('boss') }));
    await deny('erasing: cannot be opened again', () =>
      updateDoc(ledger(boss, B), { erasing: deleteField(), archived: false, ...audit('boss') }));
    await deny('erasing: cannot be renamed', () =>
      updateDoc(ledger(boss, B), { name: 'Other', ...audit('boss') }));
    await deny('erasing: nobody adds an entry', () => note(mate, 'mate', B, 600));
    await deny('erasing: not even the owner', () => note(boss, 'boss', B, 601));
    await bind(odd, 'odd', E2);
    await deny('erasing: nobody joins', () => join(odd, 'odd', B));
    await deny('erasing: no new code', async () => {
      await cool('boss');
      await bind(boss, 'boss', 'ERASE892');
      await issue(boss, 'boss', B, 'ERASE892', '');
    });
    for (const [db, uid] of [[pal, 'pal'], [mate, 'mate'], [sus, 'sus'], [odd, 'odd']]) {
      for (const [what, refs] of Object.entries({
        'an entry': [eventAt(db, B, 500)],
        'the book': [ledger(db, B)],
        'the name of the owner': [person(db, B, 'boss')],
        'the membership of the owner': [member(db, B, 'boss')],
        'the pointer': [head(db, B)],
        'a code': [code(db, E2)],
      })) {
        await deny(`erasing: ${uid} deletes ${what}`, () => remove(db, refs));
      }
      await deny(`erasing: ${uid} lists its codes`, () => getDocsFromServer(codesOf(db, B)));
    }
    await deny('erasing: the owner leaves, and the book stays', () =>
      remove(boss, [member(boss, B, 'boss')]));
    await deny('erasing: the book goes, and the owner stays in it', () =>
      remove(boss, [ledger(boss, B), head(boss, B)]));
    await deny('erasing: the pointer stays behind', () =>
      remove(boss, [ledger(boss, B), member(boss, B, 'boss')]));

    await allow('erasing: all others lose the book, also who is suspended', () =>
      remove(boss, ['pal', 'mate', 'sus'].map((uid) => member(boss, B, uid))));
    await check('erasing: it is gone from the lists of all others', async () => {
      for (const [db, uid] of [[pal, 'pal'], [mate, 'mate'], [sus, 'sus']]) {
        assert.equal((await mine(db, uid)).size, 0, uid);
      }
    });
    await deny('erasing: a former member reads the book', () => getDocFromServer(ledger(pal, B)));
    await deny('erasing: a former member reads the entries', () => getDocsFromServer(eventsOf(mate, B)));
    await check('erasing: the owner finds and deletes both codes', async () => {
      const codes = await getDocsFromServer(codesOf(boss, B));
      assert.deepEqual(codes.docs.map((d) => d.id).sort(), [E1, E2]);
      await remove(boss, codes.docs.map((d) => d.ref));
    });
    await check('erasing: all names but the own one', async () => {
      const names = (await getDocsFromServer(namesOf(boss, B))).docs.filter((d) => d.id !== 'boss');
      assert.equal(names.length, 3);
      await remove(boss, names.map((d) => d.ref));
    });
    await check('erasing: the entries, 20 at a time', async () => {
      let gone = 0;
      for (;;) {
        const some = (await getDocsFromServer(query(eventsOf(boss, B), limit(20)))).docs;
        if (!some.length) break;
        await remove(boss, some.map((d) => d.ref));
        gone += some.length;
      }
      assert.equal(gone, 45);
    });
    await allow('erasing: the book itself, with all that is left', () =>
      remove(boss, [
        person(boss, B, 'boss'), head(boss, B), member(boss, B, 'boss'), ledger(boss, B),
      ]));
    await check('erased: nothing of it is left', () =>
      seed(async (db) => {
        for (const ref of [ledger(db, B), head(db, B), code(db, E1), code(db, E2)]) {
          assert.equal((await getDocFromServer(ref)).exists(), false, ref.path);
        }
        for (const some of [eventsOf(db, B), namesOf(db, B), codesOf(db, B),
          query(collection(db, 'memberships'), where('ledger_id', '==', B))]) {
          assert.equal((await getDocsFromServer(some)).size, 0);
        }
      }));

    const alone = id(43);
    await createBook(boss, 'boss', alone, 'personal');
    await note(boss, 'boss', alone, 700);
    await allow('a personal book: started', () => startErasing(boss, 'boss', alone));
    await allow('a personal book: its entry', () => remove(boss, [eventAt(boss, alone, 700)]));
    await allow('a personal book: itself', () =>
      remove(boss, [
        person(boss, alone, 'boss'), head(boss, alone), member(boss, alone, 'boss'), ledger(boss, alone),
      ]));

    // The books of others stay as they are. Only the person goes.
    await createBook(odd, 'odd', O, 'group');
    await cool('odd');
    await bind(odd, 'odd', E1);
    await issue(odd, 'odd', O, E1, '');
    for (const [db, uid] of [[pal, 'pal'], [mate, 'mate'], [sus, 'sus']]) {
      await cool(uid);
      await bind(db, uid, E1);
      await join(db, uid, O);
      await setDoc(person(db, O, uid), personData(uid));
    }
    await setMember(odd, 'odd', O, 'mate', 'editor');
    await setMember(odd, 'odd', O, 'sus', 'viewer', false);
    await note(mate, 'mate', O, 800);
    await deny('leaving: throwing somebody else out', () => remove(pal, [member(pal, O, 'mate')]));
    await deny('leaving: taking the name of somebody else', () => remove(pal, [person(pal, O, 'mate')]));
    await deny('leaving: the owner of a book in use', () => remove(odd, [member(odd, O, 'odd')]));
    await deny('leaving: taking the own entries along', () => remove(mate, [eventAt(mate, O, 800)]));
    await allow('leaving: with the own name', () =>
      remove(mate, [person(mate, O, 'mate'), member(mate, O, 'mate')]));
    await deny('left: reads the book', () => getDocFromServer(ledger(mate, O)));
    await check('left: the entry stays for the others', async () =>
      assert.equal((await getDocsFromServer(eventsOf(pal, O))).size, 1));
    await deny('suspended: leaves, to come back with a code', () => remove(sus, [member(sus, O, 'sus')]));
    await allow('suspended: takes the own name away', () => remove(sus, [person(sus, O, 'sus')]));

    const profile = (db, uid) => doc(db, 'profiles', uid);
    await setDoc(profile(pal, 'pal'), personData('pal'));
    await deny('the profile of somebody else: deleted', () => remove(mate, [profile(mate, 'pal')]));
    await allow('the own profile: deleted', () => remove(pal, [profile(pal, 'pal')]));
    await cool('pal');
    await bind(pal, 'pal', 'GUESS234');
    await deny('the last code tried: deleted at once, to try another', () =>
      remove(pal, [ticket(pal, 'pal')]));
    await deny('the last code tried by somebody else: deleted', () =>
      remove(mate, [ticket(mate, 'pal')]));
    await cool('pal');
    await allow('the last code tried: deleted after a minute', () => remove(pal, [ticket(pal, 'pal')]));
  }

  const users = {
    anonymous: [env.unauthenticatedContext().firestore(), 'anonymous'],
    unverified: [as('owner', false), 'owner'],
    nonmember: [as('no'), 'no'],
    suspended: [as('su'), 'su'],
    viewer: [as('vi'), 'vi'],
    editor: [as('ed'), 'ed'],
    owner: [own, 'owner'],
  };
  const everyone = ['viewer', 'editor', 'owner'];
  let n = 100;
  const actions = {
    'read book': [everyone, (db) => getDocFromServer(ledger(db, G))],
    'read entries': [everyone, (db) => getDocsFromServer(collection(db, 'ledgers', G, 'events'))],
    'add entry': [
      ['editor', 'owner'],
      (db, uid) => {
        const e = id(n++);
        return setDoc(doc(db, 'ledgers', G, 'events', e), {
          entry_id: e,
          base_id: '',
          kind: 'create',
          patch: {
            money: { direction: 'debit', amount_minor: 100 },
            category: 'Food',
            payment_mode: 'cash',
            note: '',
            occurred_at: ago(5),
          },
          created_by: uid,
          ...audit(uid),
        });
      },
    ],
    rename: [['owner'], (db, uid) => updateDoc(ledger(db, G), { name: 'New', ...audit(uid) })],
    'change photo': [['owner'], (db, uid) => setPhoto(db, uid, 'hills')],
    'see roster': [everyone, (db) => roster(db, G)],
    'see names': [everyone, (db) => getDocsFromServer(collection(db, 'ledgers', G, 'people'))],
    'write own name': [everyone, (db, uid) => setDoc(person(db, G, uid), personData(uid))],
    "write someone else's name": [[], (db, uid) => setDoc(person(db, G, 'guest'), personData(uid))],
    'delete own name': [
      ['nonmember', 'suspended', ...everyone],
      (db, uid) => deleteDoc(person(db, G, uid)),
    ],
    "delete someone else's name": [[], (db) => deleteDoc(person(db, G, 'guest'))],
    'delete an entry': [[], (db) => deleteDoc(doc(db, 'ledgers', G, 'events', root))],
    'delete the book': [[], (db) => deleteDoc(ledger(db, G))],
    'delete a membership': [[], (db) => deleteDoc(member(db, G, 'guest'))],
    'write own profile': [
      ['nonmember', 'suspended', ...everyone],
      (db, uid) => setDoc(doc(db, 'profiles', uid), personData(uid)),
    ],
    "read the owner's profile": [['owner'], (db) => getDocFromServer(doc(db, 'profiles', 'owner'))],
    'list profiles': [[], (db) => getDocsFromServer(collection(db, 'profiles'))],
    'write own settings': [everyone, (db, uid) => setDoc(settings(db, uid), settingsData(uid))],
    'list own settings': [
      ['nonmember', 'suspended', ...everyone],
      (db, uid) => getDocsFromServer(collection(db, 'profiles', uid, 'books')),
    ],
    "read the owner's settings": [['owner'], (db) => getDocFromServer(settings(db, 'owner'))],
    "delete the owner's settings": [['owner'], (db) => deleteDoc(settings(db, 'owner'))],
    'change role': [['owner'], (db, uid) => setMember(db, uid, G, 'guest', 'viewer')],
    'read code pointer': [['owner'], (db) => getDocFromServer(head(db, G))],
    'look up code (only the owner holds a ticket)': [['owner'], (db) => getDocFromServer(code(db, D))],
    'list codes': [[], (db) => getDocsFromServer(collection(db, 'inviteCodes'))],
    'turn off code': [
      ['owner'],
      (db, uid) => setDoc(head(db, G), { code: '', ttl_hours: 0, ...audit(uid) }),
    ],
    archive: [['owner'], (db, uid) => updateDoc(ledger(db, G), { archived: true, ...audit(uid) })],
  };
  for (const [action, [allowed, attempt]] of Object.entries(actions)) {
    for (const [name, [db, uid]] of Object.entries(users)) {
      const expected = allowed.includes(name) ? allow : deny;
      await expected(`${name}: ${action}`, () => attempt(db, uid));
    }
  }
}

run()
  .then(() => {
    console.log('PASSED', passed);
    if (failures.length) {
      console.log('FAILED', failures.length, failures);
      process.exitCode = 1;
    }
  })
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (env) await env.cleanup();
  });
