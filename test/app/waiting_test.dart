import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/app/routes.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/features/books/book_head.dart';
import 'package:paisabook/features/books/book_switcher.dart';
import 'package:paisabook/ui/skeleton.dart';
import 'package:paisabook/ui/theme.dart';

import '../support/real_font.dart';
import '../support/tour.dart';

/// What stands on a page before its content does, and when there is none.
void main() {
  setUpAll(loadRealFont);

  testWidgets('nothing moves when a skeleton becomes a book', (tester) async {
    final tour = Tour(tester, look: (_) async {});
    await tour.start(PhoneShape.gestures, Brightness.light, 1);
    await tour.enter();
    final row = tester.getSize(find.byType(BookRow).first).height;
    await tour.goTo(Routes.book(Tour.goa));
    final head = tester.getSize(find.byType(BookHead)).height;
    await tour.stop();

    await tester.pumpWidget(
      MaterialApp(
        theme: paisaTheme(Brightness.light),
        home: const Material(
          child: Column(children: [BoneRows(count: 1), BoneHead()]),
        ),
      ),
    );
    expect(tester.getSize(find.byType(BoneRows)).height, closeTo(row, 1));
    expect(tester.getSize(find.byType(BoneHead)).height, closeTo(head, 24));
  });

  testWidgets('a book that is on its way shows its shape', (tester) async {
    final tour = Tour(tester, look: (_) async {});
    await tour.start(PhoneShape.gestures, Brightness.dark, 1);
    await tour.enter();
    tour.events.of(Tour.goa).connect(value: false);
    await tour.goTo(Routes.book(Tour.goa));
    expect(find.byType(BoneHead), findsOneWidget);
    // Without a connection it cannot come, and then nothing pretends that it does.
    await tester.pump(const Duration(seconds: 12));
    await tester.pumpAndSettle();
    expect(find.byType(BoneHead), findsNothing);
    tour.events.of(Tour.goa).connect(value: true);
    await tester.pumpAndSettle();
    expect(find.byType(BookHead), findsOneWidget);
    await tour.stop();
  });

  testWidgets('an owner alone in a book is led to an invitation', (
    tester,
  ) async {
    final tour = Tour(tester, look: (_) async {});
    await tour.start(PhoneShape.gestures, Brightness.light, 1);
    await tour.enter();
    await tour.goTo(Routes.members(Tour.goa));
    final waiting = tester.getSize(find.byType(BoneRows)).height / 3;
    tour.ledgers.members.add(const [
      Member(uid: 'alice', role: MemberRole.admin, active: true),
    ]);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(ListTile)).height, closeTo(waiting, 4));
    expect(find.text('Only you so far'), findsOneWidget);
    await tester.tap(find.text('Invite someone'));
    await tester.pumpAndSettle();
    expect(find.text('Invitation code'), findsOneWidget);
    await tour.stop();
  });

  test('no request to sign in waits for ever', () {
    expect(FirebaseSessionRepository.timeout.inSeconds, lessThanOrEqualTo(30));
  });
}
