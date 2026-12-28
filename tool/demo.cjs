// Fills the local emulators with an account that has something to look at. It uses
// the real Firebase library and signs in like anyone else, so the Rules check every
// write. It can only reach this computer.
//
//     npm run demo
//
// `npm run emulators` starts the emulators and does this right away. With `--stay` it
// then keeps them running.
const { randomBytes } = require('node:crypto');
const { initializeApp } = require('firebase/app');
const {
  connectAuthEmulator,
  getAuth,
  signInWithEmailAndPassword,
} = require('firebase/auth');
const {
  connectFirestoreEmulator,
  doc,
  getFirestore,
  serverTimestamp,
  setDoc,
  setLogLevel,
  Timestamp,
  updateDoc,
  writeBatch,
} = require('firebase/firestore');

// Exists only in the emulators, until they stop.
const account = { email: 'demo@example.test', password: 'local-demo-only' };

// The made-up people of lib/bootstrap/test_people.dart, without any books.
const others = [
  { localId: 'asha', email: 'asha@example.test', displayName: 'Asha Patil' },
  { localId: 'ravi', email: 'ravi@example.test', displayName: 'Ravi Shah' },
  { localId: 'meera', email: 'meera@example.test', displayName: 'Meera Iyer' },
];

const project = 'demo-paisabook';
const authHost = 'http://127.0.0.1:9099';
setLogLevel('silent');
const app = initializeApp({ projectId: project, apiKey: 'local' });
const auth = getAuth(app);
connectAuthEmulator(auth, authHost, { disableWarnings: true });
const db = getFirestore(app);
connectFirestoreEmulator(db, '127.0.0.1', 8484);

const newId = () => randomBytes(16).toString('hex');
const audit = (uid) => ({ updated_by: uid, updated_at: serverTimestamp() });

function daysAgo(days, hour) {
  const now = new Date();
  return Timestamp.fromDate(
    new Date(now.getFullYear(), now.getMonth(), now.getDate() - days, hour),
  );
}

// Everybody always has the same ID. So a browser that is signed in stays signed in when
// the emulators start again.
async function add(person) {
  const answer = await fetch(
    `${authHost}/identitytoolkit.googleapis.com/v1/projects/${project}/accounts`,
    {
      method: 'POST',
      // The emulator takes this for an administrator. No real server would.
      headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json' },
      body: JSON.stringify({ ...person, emailVerified: true }),
    },
  );
  if (!answer.ok) throw new Error((await answer.json()).error.message);
}

async function signIn() {
  await add({ ...account, localId: 'demo' });
  for (const person of others) await add(person);
  const { user } = await signInWithEmailAndPassword(
    auth,
    account.email,
    account.password,
  );
  return user.uid;
}

// [photo] is the name of a picture that comes with the app.
async function addBook(uid, name, kind, photo, entries) {
  const id = newId();
  const batch = writeBatch(db);
  batch.set(doc(db, 'ledgers', id), {
    owner_uid: uid,
    kind,
    name,
    currency: 'INR',
    archived: false,
    photo,
    created_at: serverTimestamp(),
    ...audit(uid),
  });
  batch.set(doc(db, 'memberships', `${id}_${uid}`), {
    ledger_id: id,
    uid,
    role: 'admin',
    active: true,
    joined_at: serverTimestamp(),
    ...audit(uid),
  });
  await batch.commit();

  const write = (opId, event) =>
    setDoc(doc(db, 'ledgers', id, 'events', opId), {
      created_by: uid,
      ...event,
      ...audit(uid),
    });
  for (const [day, rupees, category, mode, note, later] of entries) {
    const entry = newId();
    const money = (amount) => ({
      direction: amount > 0 ? 'credit' : 'debit',
      amount_minor: Math.round(Math.abs(amount) * 100),
    });
    await write(entry, {
      entry_id: entry,
      base_id: '',
      kind: 'create',
      patch: {
        money: money(rupees),
        category,
        payment_mode: mode,
        note,
        occurred_at: daysAgo(day, 9 + (day % 9)),
      },
    });
    if (later === 'deleted') {
      await write(newId(), {
        entry_id: entry,
        base_id: entry,
        kind: 'delete',
        patch: {},
      });
    } else if (later) {
      await write(newId(), {
        entry_id: entry,
        base_id: entry,
        kind: 'edit',
        patch: { money: money(later) },
      });
    }
  }
  return id;
}

async function run() {
  const uid = await signIn();
  await addBook(uid, 'Goa trip', 'group', 'beach', [
    [26, 42000, 'Salary', 'bank', 'Trip fund'],
    [22, -8400, 'Travel', 'upi', 'Train tickets, Mumbai to Madgaon'],
    [17, -12500, 'Rent', 'card', 'Villa deposit'],
    [12, 6000, 'Priya', 'upi', 'Her share'],
    [9, -999, 'Shopping', 'card', 'Entered twice', 'deleted'],
    [6, -2350, 'Shopping', 'cash', ''],
    [1, -1840, 'Food › Lunch', 'upi', 'Fish thali for four'],
    [1, -640, 'Taxi', 'cash', ''],
    [0, -1725, 'Food › Dinner', 'upi', 'Beach shack', -1275],
  ]);
  await addBook(uid, 'Home', 'personal', 'house', [
    [48, 85000, 'Salary', 'bank', ''],
    [46, -24000, 'Rent', 'bank', ''],
    [35, -9120.5, 'Shopping', 'card', ''],
    [18, 85000, 'Salary', 'bank', ''],
    [16, -24000, 'Rent', 'bank', ''],
    [9, -3180, 'Bills', 'upi', 'Electricity'],
    [2, -1460.75, 'Food', 'upi', ''],
  ]);
  const shop = await addBook(uid, 'Old shop', 'group', 'shop', [
    [60, 12000, 'Sales', 'cash', ''],
  ]);
  await updateDoc(doc(db, 'ledgers', shop), { archived: true, ...audit(uid) });
}

run().then(
  () => {
    console.log('Ready. The account is at the top of tool/demo.cjs.');
    if (!process.argv.includes('--stay')) process.exit(0);
    setInterval(() => {}, 1 << 30);
  },
  (error) => {
    console.error(
      /EXISTS|DUPLICATE/.test(error.message)
        ? 'The demo account is already there.'
        : `Failed: ${error.message}. Are the emulators running?`,
    );
    process.exit(1);
  },
);
