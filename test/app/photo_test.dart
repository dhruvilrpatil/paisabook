import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/data/repositories/book_directory.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/book_picture.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/features/books/book_photo.dart';

import '../support/fake_server.dart';
import '../support/fakes.dart';
import '../support/test_app.dart';

/// The photo of a book, from “Manage book” to every place that shows it.
void main() {
  final group = 'a' * 32;
  late FakeSessions sessions;
  late FakeBookSource source;
  late FakeLedgers ledgers;

  setUp(() {
    sessions = FakeSessions();
    source = FakeBookSource();
    ledgers = FakeLedgers();
  });

  void confirm({BookPicture? picture, MemberRole role = MemberRole.admin}) {
    source.membershipUpdates.add([
      RemoteMembership(ledgerId: group, role: role, active: true),
    ]);
    source.ledgerUpdates.add(
      RemoteLedger(
        id: group,
        name: 'Goa trip',
        kind: BookKind.group,
        ownerUid: 'alice',
        archived: false,
        picture: picture,
      ),
    );
  }

  Future<void> open(
    WidgetTester tester, {
    Future<Uint8List?> Function()? photos,
    BookPicture? picture,
  }) async {
    useStillDevice(tester);
    await tester.pumpWidget(
      testApp(
        sessions: sessions,
        opener: FakeOpener(),
        source: source,
        events: FakeDevice(FakeServer()..setRole('alice', 'admin'), 'alice'),
        ledgers: ledgers,
        photoSource: photos,
      ),
    );
    await tester.pump();
    sessions.controller.add(const VerifiedSession('alice'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      confirm(picture: picture);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Goa trip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage book'));
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  /// Opening a picture takes real time, which a test has to wait for.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  /// What the book on the page shows.
  BookPicture? shown(WidgetTester tester) =>
      tester.widget<BookPhoto>(find.byType(BookPhoto).last).picture;

  final png = img.encodePng(img.Image(width: 640, height: 480));

  testWidgets('one of the ready-made pictures', (tester) async {
    await open(tester);
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    expect(find.text('Everyone in this book sees it.'), findsOneWidget);
    expect(
      find.text('Choose from your device'),
      findsNothing,
      reason: 'this device cannot show its photos',
    );
    expect(find.text('Back to the pattern'), findsNothing);
    for (final scene in Scene.values) {
      expect(find.bySemanticsLabel(scene.label), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Mountains'));
    await tester.tap(find.text('Mountains'));
    await tester.pumpAndSettle();
    expect(ledgers.pictures, [const ScenePicture(Scene.hills)]);
    expect(find.text('Photo changed.'), findsOneWidget);
    // It shows what the server confirmed, here and on every other page.
    expect(shown(tester), isNull);
    confirm(picture: const ScenePicture(Scene.hills));
    await tester.pumpAndSettle();
    expect(shown(tester), const ScenePicture(Scene.hills));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(shown(tester), const ScenePicture(Scene.hills));
    await finish(tester);
  });

  testWidgets('a photo of the device is made small and sent', (tester) async {
    await open(tester, photos: () async => png);
    // Touching the photo leads to the same choice.
    await tester.tap(find.byIcon(Icons.photo_camera), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from your device'));
    await until(tester, () => ledgers.pictures.isNotEmpty);
    final photo = ledgers.pictures.single! as PhotoPicture;
    expect(jpegSize(photo.jpeg), (width: 256, height: 256));
    expect(photo.jpeg.length, lessThanOrEqualTo(maxPhotoBytes));
    confirm(picture: photo);
    await tester.pumpAndSettle();
    expect(shown(tester), photo);
    expect(find.byType(Image), findsOneWidget);
    await finish(tester);
  });

  testWidgets('back to the pattern, and the same again changes nothing', (
    tester,
  ) async {
    await open(tester, picture: const ScenePicture(Scene.beach));
    Future<void> choose(String name) async {
      await tester.tap(find.text('Change photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    await choose('Beach');
    expect(ledgers.pictures, isEmpty);
    await choose('Back to the pattern');
    expect(ledgers.pictures, [null]);
    await finish(tester);
  });

  testWidgets('closing the choice keeps everything usable', (tester) async {
    final answer = Completer<Uint8List?>();
    await open(tester, photos: () => answer.future);
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from your device'));
    await tester.pumpAndSettle();
    // A browser may never say that it was closed.
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(find.text('Rename book'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    answer.complete(null);
    await tester.pumpAndSettle();
    expect(ledgers.calls, isEmpty);
    expect(find.text('Photo changed.'), findsNothing);
    await finish(tester);
  });

  testWidgets('says why it did not work', (tester) async {
    Future<Uint8List?> Function() photos = () async =>
        Uint8List.fromList([1, 2, 3]);
    await open(tester, photos: () => photos());
    Future<void> choose() async {
      await tester.tap(find.text('Change photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from your device'));
      await tester.pump();
    }

    final notOpened = find.textContaining('cannot be opened');
    await choose();
    await until(tester, () => notOpened.evaluate().isNotEmpty);
    expect(notOpened, findsOneWidget);
    expect(ledgers.pictures, isEmpty);

    photos = () => throw const PhotoFailure(PhotoProblem.unavailable);
    await choose();
    await tester.pumpAndSettle();
    expect(find.textContaining('no app that can show'), findsOneWidget);

    photos = () async => png;
    ledgers.failure = const RemoteFailure(RemoteProblem.offline);
    await choose();
    await until(tester, () => ledgers.pictures.isNotEmpty);
    expect(find.textContaining('could not reach the server'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(shown(tester), isNull);
    await finish(tester);
  });

  testWidgets('the choice can be used with large text and a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(
      tester,
      photos: () async => null,
      picture: const ScenePicture(Scene.car),
    );
    tester.view
      ..physicalSize = const Size(320, 700)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Car')),
      isSemantics(isButton: true, isSelected: true),
    );
    semantics.dispose();
    await finish(tester);
  });
}
