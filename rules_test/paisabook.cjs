const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  doc,
  setDoc,
  getDocFromServer,
  query,
  where,
  collection,
  updateDoc,
  writeBatch,
  getDocsFromServer,
  deleteDoc,
  serverTimestamp,
  Timestamp,
  setLogLevel,
} = require('firebase/firestore');
const fs = require('node:fs');
const assert = require('node:assert/strict');
setLogLevel('silent');
let passed = 0,
  env;
async function check(name, fn) {
  process.stdout.write(name + ' ... ');
  await fn;
  passed++;
  console.log('PASS');
}
const yes = (n, p) => check(n, assertSucceeds(p));
const no = (n, p) => check(n, assertFails(p));
async function run() {
  const [host, port] = process.env.FIRESTORE_EMULATOR_HOST.split(':');
  assert.ok(['localhost', '127.0.0.1'].includes(host));
  env = await initializeTestEnvironment({
    projectId: 'demo-paisabook',
    firestore: { host, port: Number(port), rules: fs.readFileSync('firestore.rules', 'utf8') },
  });
  await env.clearFirestore();
  const db = (u, v = true) => env.authenticatedContext(u, { email_verified: v }).firestore();
  const a = db('a'),
    b = db('b'),
    c = db('c'),
    d = db('d'),
    x = db('x'),
    un = db('g', false),
    anon = env.unauthenticatedContext().firestore();
  const id = (n) => n.toString(16).padStart(32, '0'),
    l = id(1),
    p = id(2),
    m = id(3),
    C = 'A2345XYZ',
    D = 'J8PQRST2';
  const t = serverTimestamp(),
    rt = (u) => ({ updated_by: u, updated_at: t });
  const L = (w, i = l) => doc(w, 'ledgers', i),
    M = (w, u, i = l) => doc(w, 'memberships', i + '_' + u),
    A = (w, u) => doc(w, 'inviteAttempts', u);
  const H = (w, i = l) => doc(w, 'inviteHeads', i),
    I = (w, k = C) => doc(w, 'inviteCodes', k);
  const E = (w, n, i = l) => doc(w, 'ledgers', i, 'events', id(n));
  const book = (u, kind = 'group') => ({
    kind,
    owner_uid: u,
    name: 'Trip',
    currency: 'INR',
    archived: false,
    created_at: t,
    ...rt(u),
  });
  const mem = (u, role = 'viewer', i = l) => ({
    role,
    uid: u,
    ledger_id: i,
    active: true,
    joined_at: t,
    ...rt(u),
  });
  const start = (w, u, i = l, k = 'group') =>
    writeBatch(w)
      .set(L(w, i), book(u, k))
      .set(M(w, u, i), mem(u, 'admin', i))
      .commit();
  const get = getDocFromServer,
    list = getDocsFromServer;
  await no('orphan ledger', setDoc(L(a), book('a')));
  await no('orphan owner', setDoc(M(a, 'a'), mem('a', 'admin')));
  await yes('group bootstrap', start(a, 'a'));
  await yes('personal bootstrap', start(a, 'a', p, 'personal'));
  await yes('second group', start(x, 'x', m));
  await no('unverified bootstrap', start(un, 'g', id(4)));
  await yes('admin read ledger', get(L(a)));
  await no('anon read', get(L(anon)));
  await no('outsider read', get(L(b)));
  await no('ledger list', list(collection(a, 'ledgers')));
  await yes('self discover', list(query(collection(a, 'memberships'), where('uid', '==', 'a'))));
  await yes('admin roster', list(query(collection(a, 'memberships'), where('ledger_id', '==', l))));
  await no('unfiltered members', list(collection(b, 'memberships')));
  await no('unchangeable owner', updateDoc(L(a), { owner_uid: 'b', ...rt('a') }));
  await no('cannot demote owner', updateDoc(M(a, 'a'), { role: 'viewer', ...rt('a') }));
  await no(
    'personal roster by non-owner',
    list(query(collection(b, 'memberships'), where('ledger_id', '==', p))),
  );
  await no('anonymous ledger list', list(collection(anon, 'ledgers')));
  await no('extra ledger counter', updateDoc(L(a), { total: 1, ...rt('a') }));
  await no('self-admin', setDoc(M(b, 'b'), mem('b', 'admin')));
  await no('self-editor', setDoc(M(b, 'b'), mem('b', 'editor')));
  await no('ungated member', setDoc(M(b, 'b'), mem('b')));
  const ticket = (k = C) => ({ code: k, at: t });
  const bindTicket = (w, u, k = C) => setDoc(A(w, u), ticket(k));
  const head = (u, k = C, ttl = 24) => ({ code: k, ttl_hours: ttl, ...rt(u) });
  const inv = (u, i = l, ttl = 24) => ({ ledger_id: i, created_by: u, created_at: t, ttl_hours: ttl });
  const issue = (w, u, k = C, i = l) =>
    writeBatch(w).set(H(w, i), head(u, k)).set(I(w, k), inv(u, i)).commit();
  const seed = (fn) => env.withSecurityRulesDisabled((ctx) => fn(ctx.firestore()));
  const old = (sec) => Timestamp.fromMillis(Date.now() - sec * 1000);
  const age = (u, sec = 65) => seed((w) => updateDoc(A(w, u), { at: old(sec) }));
  await no('issue without ticket', issue(a, 'a'));
  await no('fake time', setDoc(A(b, 'b'), { code: C, at: old(60) }));
  await no('malformed code', bindTicket(b, 'b', 'ABC01IO!'));
  await no('other user ticket', bindTicket(a, 'b'));
  await yes('admin ticket', bindTicket(a, 'a'));
  await no('personal invite', issue(a, 'a', C, p));
  await no('orphan invite', setDoc(I(a), inv('a')));
  await no('orphan pointer', setDoc(H(a), head('a')));
  await no(
    'mismatched expiry',
    writeBatch(a)
      .set(H(a), head('a'))
      .set(I(a), inv('a', l, 1))
      .commit(),
  );
  await yes('atomic issue', issue(a, 'a'));
  await no('ungated code get', get(I(b)));
  await no('invite scans', list(collection(a, 'inviteCodes')));
  await no('private head', get(H(b)));
  await yes('invalid guess charged', bindTicket(b, 'b', D));
  await no('wrong guess', get(I(b, D)));
  await no('read different code', get(I(b)));
  await no('guess rebind', bindTicket(b, 'b'));
  await no('delete limiter', deleteDoc(A(b, 'b')));
  await no('join using ledger id', setDoc(M(b, 'b'), mem('b')));
  await no('read someone else ticket', get(A(c, 'b')));
  await no('one batch bypass', writeBatch(c).set(A(c, 'c'), ticket()).set(M(c, 'c'), mem('c')).commit());
  await age('b');
  await yes('fresh ticket after cooldown', bindTicket(b, 'b'));
  await yes('active code get', get(I(b)));
  await no('join different group', setDoc(M(b, 'b', m), mem('b', 'viewer', m)));
  await no('join personal', setDoc(M(b, 'b', p), mem('b', 'viewer', p)));
  await no('join as editor', setDoc(M(b, 'b'), mem('b', 'editor')));
  await no('join as other', setDoc(M(b, 'c'), mem('c')));
  await yes('join viewer', setDoc(M(b, 'b'), mem('b')));
  await yes('viewer read', get(L(b)));
  await no('outsider roster', list(query(collection(x, 'memberships'), where('ledger_id', '==', l))));
  // The owner of the app decided on 26 December 2026 that members see each other.
  await yes('viewer roster', list(query(collection(b, 'memberships'), where('ledger_id', '==', l))));
  await no('viewer elevate', updateDoc(M(b, 'b'), { role: 'editor', ...rt('b') }));
  await no('cross-ledger admin', updateDoc(M(x, 'b'), { role: 'editor', ...rt('x') }));
  await no('viewer invite', setDoc(H(b), head('b', '', 0)));
  await no('unbound collision probe', issue(x, 'x', D, m));
  await no('unbound head replacement', setDoc(H(x, m), head('x', D)));
  await yes('second owner ticket', bindTicket(x, 'x'));
  await no('global collision', issue(x, 'x', C, m));
  await no('archive with live pointer', updateDoc(L(a), { archived: true, ...rt('a') }));
  await yes('third party ticket', bindTicket(c, 'c'));
  await age('c', 130);
  await no('stale ticket read', get(I(c)));
  await no('stale ticket join', setDoc(M(c, 'c'), mem('c')));
  await age('a');
  await yes('new code ticket', bindTicket(a, 'a', D));
  await yes('rotate', issue(a, 'a', D));
  await no('rotated code get', get(I(b)));
  await no('rotated code join', setDoc(M(x, 'x'), mem('x')));
  await no('reclaim old code', issue(x, 'x', C, m));
  await yes('replacement code ticket', bindTicket(c, 'c', D));
  await yes('replacement code join', setDoc(M(c, 'c'), mem('c')));
  await yes('revoke code', setDoc(H(a), head('a', '', 0)));
  await no('revoked code read', get(I(c, D)));
  await yes('revoked ticket', bindTicket(d, 'd', D));
  await no('revoked join', setDoc(M(d, 'd'), mem('d')));
  await no('reactivate old code', setDoc(H(a), head('a', D)));
  await no('delete code', deleteDoc(I(a, D)));
  const data = {
    money: { direction: 'credit', amount_minor: 12000 },
    category: 'Pay',
    payment_mode: 'upi',
    note: '',
    occurred_at: old(100),
  };
  const root = (u, n = 10) => ({
    kind: 'create',
    entry_id: id(n),
    base_id: '',
    created_by: u,
    patch: data,
    ...rt(u),
  });
  const edit = (u, patch, base = 10) => ({
    ...root('a'),
    base_id: id(base),
    kind: 'edit',
    patch,
    ...rt(u),
  });
  const del = (u, base = 10) => ({ ...edit(u, {}, base), kind: 'delete' });
  const role = (who, r, active = true) => updateDoc(M(a, who), { role: r, active, ...rt('a') });
  await yes('create', setDoc(E(a, 10), root('a')));
  await no('viewer append', setDoc(E(b, 11), root('b', 11)));
  await yes('viewer list', list(collection(b, 'ledgers', l, 'events')));
  await no('outsider list', list(collection(x, 'ledgers', l, 'events')));
  await yes('promote', role('b', 'editor'));
  await yes('editor create', setDoc(E(b, 11), root('b', 11)));
  // Real emulator writes from two independent disconnected SDK clients.
  const { disableNetwork, enableNetwork, getDocFromCache, onSnapshot } = require('firebase/firestore');
  const cash = (amount_minor, direction = 'debit') => ({ direction, amount_minor });
  const create = (u, n, money) => ({ ...root(u, n), patch: { ...data, money } });
  const change = (u, patch, base = 21) => ({ ...edit(u, patch, base), entry_id: id(21) });
  const events = (w) => collection(w, 'ledgers', l, 'events');
  const compare = (f, g) =>
    f.updated_at.seconds - g.updated_at.seconds ||
    f.updated_at.nanoseconds - g.updated_at.nanoseconds ||
    (f.id < g.id ? -1 : f.id > g.id ? 1 : 0);
  function totals(rows) {
    const unique = [...new Map(rows.map((r) => [r.id, r])).values()].sort(compare);
    const state = new Map();
    for (const e of unique) if (e.kind === 'create') state.set(e.entry_id, { ...e.patch });
    for (const e of unique) if (e.kind === 'edit') Object.assign(state.get(e.entry_id), e.patch);
    for (const e of unique) if (e.kind === 'delete') state.delete(e.entry_id);
    let income = 0n,
      expense = 0n;
    for (const { money } of state.values()) {
      if (money.direction === 'credit') income += BigInt(money.amount_minor);
      else expense += BigInt(money.amount_minor);
    }
    return [income, expense, income - expense, state.get(id(21))?.note];
  }
  const rows = (s) =>
    s.docs.filter((doc) => doc.id >= id(20)).map((doc) => ({ id: doc.id, ...doc.data() }));
  await yes('opening credit', setDoc(E(a, 20), create('a', 20, cash(100000, 'credit'))));
  await yes('opening debit', setDoc(E(a, 21), create('a', 21, cash(20000))));
  await Promise.all([list(events(a)), list(events(b))]);
  async function round(left, right, first, count, expected) {
    let stop, timer;
    const seen = new Promise((resolve, reject) => {
      timer = setTimeout(() => reject(new Error('viewer timeout')), 15000);
      stop = onSnapshot(
        events(c),
        { includeMetadataChanges: true },
        (s) => {
          if (!s.metadata.fromCache && !s.metadata.hasPendingWrites && rows(s).length === count)
            resolve(rows(s));
        },
        reject,
      );
    });
    try {
      await Promise.all([disableNetwork(a), disableNetwork(b)]);
      const queue = (w, ops) => ops.map(([n, payload]) => setDoc(E(w, n), payload));
      const pending = [queue(a, left), queue(b, right)];
      for (const [w, ops] of [
        [a, left],
        [b, right],
      ])
        for (const [n] of ops)
          assert.equal((await getDocFromCache(E(w, n))).metadata.hasPendingWrites, true);
      for (const ix of [first, 1 - first]) {
        await enableNetwork([a, b][ix]);
        await Promise.all(pending[ix]);
      }
      const viewer = await seen;
      assert.equal(viewer.length, count);
      for (const log of [viewer, rows(await list(events(a))), rows(await list(events(b)))])
        assert.deepEqual(totals([...log, ...log].reverse()), expected);
    } finally {
      clearTimeout(timer);
      stop();
    }
  }
  await check(
    'offline adds and disjoint edits B then A',
    round(
      [
        [22, create('a', 22, cash(7550))],
        [23, change('a', { money: cash(25000) })],
      ],
      [
        [24, create('b', 24, cash(50000, 'credit'))],
        [25, change('b', { note: 'Lunch' })],
      ],
      1,
      6,
      [150000n, 32550n, 117450n, 'Lunch'],
    ),
  );
  await check(
    'same field A then B',
    round(
      [[26, change('a', { money: cash(26000) }, 23)]],
      [[27, change('b', { money: cash(30000) }, 23)]],
      0,
      8,
      [150000n, 37550n, 112450n, 'Lunch'],
    ),
  );
  await check(
    'delete then delayed edit',
    round(
      [[28, { ...change('a', {}, 27), kind: 'delete' }]],
      [[29, change('b', { money: cash(40000) }, 27)]],
      0,
      10,
      [150000n, 7550n, 142450n, undefined],
    ),
  );
  await no('editor rename', updateDoc(L(b), { name: 'Changed', ...rt('b') }));
  await no('editor invite', setDoc(H(b), head('b', '', 0)));
  await no('editor manage roles', updateDoc(M(b, 'c'), { role: 'editor', ...rt('b') }));
  await no('overwrite', setDoc(E(a, 10), root('a')));
  await no('purge', deleteDoc(E(a, 10)));
  await no('forged creator', setDoc(E(b, 12), { ...root('b', 12), created_by: 'a' }));
  await no('forged actor', setDoc(E(b, 12), { ...root('b', 12), updated_by: 'a' }));
  await no('forged audit time', setDoc(E(b, 12), { ...root('b', 12), updated_at: old(60) }));
  await no('incomplete create', setDoc(E(b, 12), { ...root('b', 12), patch: { note: 'x' } }));
  await no('wrong root', setDoc(E(b, 12), root('b', 13)));
  await no('unknown base', setDoc(E(b, 12), edit('b', { note: 'x' }, 99)));
  await no('other entry base', setDoc(E(b, 12), edit('b', { note: 'x' }, 11)));
  await no('changed creator', setDoc(E(b, 12), { ...edit('b', { note: 'x' }), created_by: 'b' }));
  for (const [i, patch] of [
    {},
    { evil: 1 },
    { note: 'z'.repeat(501) },
    { money: { direction: 'debit' } },
    { payment_mode: 'foo' },
    { occurred_at: 'yesterday' },
    { category: '' },
    { note: 2 },
    ...[0, -1, 1.5, 1000000000000].map((amount_minor) => ({
      money: { direction: 'debit', amount_minor },
    })),
  ].entries())
    await no('invalid patch ' + i, setDoc(E(b, 12), edit('b', patch)));
  await yes('editor patch', setDoc(E(b, 12), edit('b', { note: 'tea' })));
  await yes(
    'parallel amount',
    setDoc(E(a, 13), edit('a', { money: { direction: 'debit', amount_minor: 101 } })),
  );
  await yes('editor delete', setDoc(E(b, 14), del('b', 12)));
  await yes('delayed sibling retained', setDoc(E(a, 15), edit('a', { payment_mode: 'cash' }, 13)));
  await no('delete as parent', setDoc(E(a, 16), edit('a', { note: 'revive' }, 14)));
  await no('unknown entry key', setDoc(E(a, 16), { ...root('a', 16), balance: 1 }));
  await no('delete payload', setDoc(E(b, 16), { ...del('b'), patch: { note: 'x' } }));
  await no('cross-ledger base', setDoc(E(a, 16, p), edit('a', { note: 'x' })));
  await no('viewer delete', setDoc(E(c, 16), del('c')));
  await yes('archive', updateDoc(L(a), { archived: true, ...rt('a') }));
  await no('archived append', setDoc(E(a, 16), root('a', 16)));
  await yes('archived read', get(E(c, 10)));
  await yes('unarchive', updateDoc(L(a), { archived: false, ...rt('a') }));
  await disableNetwork(b);
  const deniedWrite = assertFails(setDoc(E(b, 31), root('b', 31)));
  assert.equal((await getDocFromCache(E(b, 31))).metadata.hasPendingWrites, true);
  await yes('disable', role('b', 'viewer', false));
  await enableNetwork(b);
  await check('offline write rejected after removal', deniedWrite);
  assert.equal((await get(E(a, 31))).exists(), false);
  await no('revoked read', get(E(b, 10)));
  await no('revoked append', setDoc(E(b, 16), root('b', 16)));
  await no('revoked rejoin', setDoc(M(b, 'b'), mem('b')));
  await yes('restore viewer', role('b', 'viewer'));
  await yes('restored read', get(E(b, 10)));
  await seed((w) =>
    writeBatch(w)
      .set(H(w), head('a', D))
      .update(I(w, D), { created_at: old(90000) })
      .commit(),
  );
  await age('d');
  await yes('expired code ticket', bindTicket(d, 'd', D));
  await no('expired code read', get(I(d, D)));
  await no('expired code join', setDoc(M(d, 'd'), mem('d')));
}
run()
  .then(() => console.log('PASSED', passed))
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (env) await env.cleanup();
  });
