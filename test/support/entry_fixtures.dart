import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/domain/place.dart';

String opId(int n) => n.toRadixString(16).padLeft(32, '0');

Money credit(int paise) => Money(Direction.credit, paise);
Money debit(int paise) => Money(Direction.debit, paise);

EntryPatch full(Money money, {String note = ''}) => EntryPatch(
  money: money,
  category: 'Food',
  paymentMode: PaymentMode.cash,
  note: note,
  occurredAtMicros: 1700000000000000,
);

EntryEvent created(int id, Money money, {String by = 'a', int? at}) =>
    EntryEvent(
      opId: opId(id),
      entryId: opId(id),
      baseId: '',
      kind: EventKind.create,
      patch: full(money),
      createdBy: by,
      updatedBy: by,
      updatedAt: at == null ? null : ServerTime(at, 0),
    );

EntryEvent changed(
  int id,
  int entry,
  EntryPatch patch, {
  int? base,
  String by = 'a',
  String creator = 'a',
  int? at,
  int nanos = 0,
}) => EntryEvent(
  opId: opId(id),
  entryId: opId(entry),
  baseId: opId(base ?? entry),
  kind: EventKind.edit,
  patch: patch,
  createdBy: creator,
  updatedBy: by,
  updatedAt: at == null ? null : ServerTime(at, nanos),
);

EntryEvent removed(
  int id,
  int entry, {
  int? base,
  String by = 'a',
  String creator = 'a',
  int? at,
}) => EntryEvent(
  opId: opId(id),
  entryId: opId(entry),
  baseId: opId(base ?? entry),
  kind: EventKind.delete,
  patch: EntryPatch.empty,
  createdBy: creator,
  updatedBy: by,
  updatedAt: at == null ? null : ServerTime(at, 0),
);

/// A second, deliberately simple calculation to compare the app against. It
/// shares no code with the reducer: for every field it looks for the newest
/// change that touches it.
({BigInt income, BigInt expense, Map<String, String> live}) oracle(
  Iterable<EntryEvent> log,
) {
  final events = {for (final e in log) e.opId: e}.values.toList();
  var income = BigInt.zero;
  var expense = BigInt.zero;
  final live = <String, String>{};
  bool later(EntryEvent a, EntryEvent b) {
    final (x, y) = (a.updatedAt!, b.updatedAt!);
    if (x.seconds != y.seconds) return x.seconds > y.seconds;
    if (x.nanoseconds != y.nanoseconds) return x.nanoseconds > y.nanoseconds;
    return a.opId.compareTo(b.opId) > 0;
  }

  for (final root in events.where((e) => e.kind == EventKind.create)) {
    final mine = events.where((e) => e.entryId == root.opId).toList();
    if (mine.any((e) => e.kind == EventKind.delete)) continue;
    T newest<T>(T? Function(EntryPatch) read) {
      EntryEvent? best;
      for (final e in mine) {
        if (e.kind != EventKind.edit || read(e.patch) == null) continue;
        if (best == null || later(e, best)) best = e;
      }
      return read((best ?? root).patch) as T;
    }

    final money = newest((p) => p.money);
    if (money.direction == Direction.credit) {
      income += BigInt.from(money.amountMinor);
    } else {
      expense += BigInt.from(money.amountMinor);
    }
    live[root.opId] = [
      money.direction.name,
      money.amountMinor,
      newest((p) => p.category),
      newest((p) => p.paymentMode).name,
      newest((p) => p.note),
      newest((p) => p.occurredAtMicros),
      newest<Place?>((p) => p.place)?.coordinates,
    ].join('|');
  }
  return (income: income, expense: expense, live: live);
}

String describe(EntryPatch v) => [
  v.money!.direction.name,
  v.money!.amountMinor,
  v.category,
  v.paymentMode!.name,
  v.note,
  v.occurredAtMicros,
  v.place?.coordinates,
].join('|');
