import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/data/place/place_device.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/failures.dart';

import '../test/support/entry_fixtures.dart';
import '../test/support/real_font.dart';
import '../test/support/tour.dart';

/// Presses, writes and swipes at random, to find what nobody thought of. Not a part of
/// the usual tests. Every walk can be repeated with its number:
///
///     flutter test tool/wander_test.dart --dart-define=FROM=1 --dart-define=TO=8
void main() {
  setUpAll(loadRealFont);
  const from = int.fromEnvironment('FROM', defaultValue: 1);
  const to = int.fromEnvironment('TO', defaultValue: 6);
  const steps = int.fromEnvironment('STEPS', defaultValue: 160);
  for (var walk = from; walk <= to; walk++) {
    testWidgets('walk $walk', (tester) async {
      final wanderer = _Wanderer(tester, Random(walk));
      await wanderer.walk(steps);
      expect(wanderer.faults.join('\n\n'), '');
    });
  }
}

class _Wanderer {
  _Wanderer(this.tester, this.chance);

  final WidgetTester tester;
  final Random chance;
  late final tour = Tour(tester, look: (_) async {});
  final steps = <String>[];
  final faults = <String>{};
  int _id = 5000;

  T _one<T>(List<T> list) => list[chance.nextInt(list.length)];

  Future<void> walk(int count) async {
    final before = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.toString();
      final what = text
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .where(
            (line) =>
                !line.contains('EXCEPTION CAUGHT') &&
                !line.contains('◢◤') &&
                !line.startsWith('The following'),
          )
          .take(8)
          .join(' | ');
      final where = RegExp(r'(lib/[\w/]+\.dart[:\d]*)')
          .firstMatch(text)
          ?.group(1);
      faults.add(
        '$what\n   at $where\n   after ${steps.reversed.take(6).toList().reversed.join(' > ')}',
      );
    };
    try {
      final phone = _one([
        PhoneShape.gestures,
        PhoneShape.buttons,
        PhoneShape.island,
        PhoneShape.lying,
        PhoneShape.window,
      ]);
      final scale = _one([1.0, 1.0, 1.3, 2.0]);
      steps.add('${phone.name} at $scale');
      await tour.start(phone, _one(Brightness.values), scale);
      if (chance.nextBool()) await _still(false);
      await tour.enter();
      await tour.goTo('/books/open/${_one([Tour.goa, Tour.home, Tour.shop])}');
      for (var i = 0; i < count && faults.length < 4; i++) {
        await _step();
      }
      await tour.stop();
    } on Object catch (error, trace) {
      faults.add(
        '$error\n${'$trace'.split('\n').where((l) => l.contains('paisabook')).take(4).join('\n')}'
        '\n   after ${steps.reversed.take(6).toList().reversed.join(' > ')}',
      );
    } finally {
      FlutterError.onError = before;
    }
  }

  Future<void> _still(bool value) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: value);
  }

  Future<void> _settle() async {
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> _step() async {
    switch (chance.nextInt(100)) {
      case < 62:
        await _press();
      case < 68:
        await _press(long: true);
      case < 78:
        await _write();
      case < 86:
        await _swipe();
      case < 91:
        steps.add('back');
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.navigation.name,
          SystemChannels.navigation.codec.encodeMethodCall(
            const MethodCall('popRoute'),
          ),
          (_) {},
        );
      case < 97:
        _happen();
      default:
        steps.add('elsewhere');
        await tour.goTo(
          _one([
            '/books',
            '/books/account',
            '/books/account/delete',
            '/books/open/${Tour.goa}',
            '/books/open/${Tour.home}',
            '/books/open/${Tour.goa}/categories',
            '/books/open/${Tour.goa}/manage',
            '/books/open/${Tour.goa}/account/cash',
            '/books/open/${Tour.goa}/account/upi',
            '/books/open/${Tour.goa}/distribution',
          ]),
        );
    }
    await _settle();
  }

  bool _isButton(Widget widget) => switch (widget) {
    InkResponse(onTap: != null) || GestureDetector(onTap: != null) => true,
    _ => false,
  };

  Future<void> _press({bool long = false}) async {
    final buttons = find.byWidgetPredicate(_isButton).hitTestable().evaluate();
    if (buttons.isEmpty) return;
    final chosen = buttons.elementAt(chance.nextInt(buttons.length));
    final box = chosen.renderObject! as RenderBox;
    final at = box.localToGlobal(box.size.center(Offset.zero));
    steps.add('${long ? 'hold' : 'press'} ${_words(chosen)}');
    if (long) {
      await tester.longPressAt(at);
    } else {
      await tester.tapAt(at);
      // Impatient people press twice.
      if (chance.nextInt(8) == 0) await tester.tapAt(at);
    }
  }

  Future<void> _write() async {
    final fields = find.byType(EditableText).hitTestable().evaluate().toList();
    if (fields.isEmpty) return;
    final text = _one([
      '',
      '250',
      '99.50',
      '0',
      '-5',
      '1840÷4',
      '12×',
      '1e9',
      '999999999999999',
      'Food',
      'Food › Dinner',
      '   ',
      'नमस्ते चाय',
      '😀😀',
      'x' * 300,
      'K7PM4XQ9',
      'a@b.c',
    ]);
    steps.add(
      'write ${text.length > 20 ? '${text.length} letters' : '“$text”'}',
    );
    final field = _one(fields);
    if (!(field.widget as EditableText).readOnly) {
      await tester.showKeyboard(find.byElementPredicate((e) => e == field));
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        ),
      );
      if (chance.nextInt(3) == 0) {
        await tester.testTextInput.receiveAction(TextInputAction.done);
      }
    }
  }

  Future<void> _swipe() async {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final start = Offset(
      size.width * (0.1 + 0.8 * chance.nextDouble()),
      size.height * (0.2 + 0.6 * chance.nextDouble()),
    );
    final by = _one([
      const Offset(0, -300),
      const Offset(0, 300),
      const Offset(0, -900),
      const Offset(-160, 0),
      const Offset(160, 0),
    ]);
    steps.add('swipe ${by.dx.round()},${by.dy.round()}');
    await tester.flingFrom(start, by, 900);
  }

  void _happen() {
    final server = tour.events.of(Tour.goa).server;
    switch (chance.nextInt(9)) {
      case 0:
        steps.add('offline');
        tour.events.of(Tour.goa).connect(value: false);
      case 1:
        steps.add('online');
        tour.events.of(Tour.goa).connect(value: true);
      case 2:
        steps.add('another member writes');
        if (server.roles['bobbob99'] == 'editor') {
          server.write(
            'bobbob99',
            EntryEvent.create(
              opId: opId(_id++),
              actor: 'bobbob99',
              patch: full(debit(1 + chance.nextInt(90000))),
            ),
          );
        }
      case 3:
        steps.add('the phone is turned');
        tester.view.physicalSize = tester.view.physicalSize.flipped;
      case 4:
        steps.add('text gets another size');
        tester.platformDispatcher.textScaleFactorTestValue = _one([1, 1.5, 2]);
      case 5:
        steps.add('the place is found');
        try {
          tour.place.find(4.0 + chance.nextInt(900));
        } on Object {
          // Nobody is looking.
        }
      case 6:
        steps.add('the place fails');
        try {
          tour.place.fail(_one(PlaceProblem.values));
        } on Object {
          // Nobody is looking.
        }
      case 7:
        steps.add('the library fails, or does again');
        tour.ledgers.failure = tour.ledgers.failure == null
            ? RemoteFailure(_one(RemoteProblem.values))
            : null;
      default:
        steps.add('the books are confirmed');
        tour.confirmBooks();
    }
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
    tour.place.answer = _one(PlacePermission.values);
    if (tour.sessions.calls.contains('signOut')) {
      tour.sessions.calls.clear();
      tour.sessions.controller.add(const VerifiedSession('alice'));
    }
  }

  String _words(Element element) {
    final words = <String>[];
    void look(Element element) {
      if (element.widget case final RichText text) {
        final plain = text.text.toPlainText();
        words.add(
          plain.runes.any((r) => r >= 0xe000 && r < 0xf900) ? '▢' : plain,
        );
      }
      if (words.length < 4) element.visitChildren(look);
    }

    look(element);
    final all = words.join(' ').replaceAll('\n', ' ');
    return '“${all.length > 30 ? all.substring(0, 30) : all}”';
  }
}
