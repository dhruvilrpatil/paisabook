import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/person.dart';

void main() {
  test('names are tidied, and nothing invisible is kept', () {
    expect(normalizePersonName('  Asha \n  Patil '), 'Asha Patil');
    expect(normalizePersonName('As\u200Bha\u202E'), 'Asha');
    // Marathi and emoji need what joins letters.
    for (final name in ['र\u094D\u200Dय', '👩\u200D🌾', 'क्\u200Cष']) {
      expect(normalizePersonName(name), name);
    }
    for (final none in ['', '  ', '\u200B', '\u200D', 'x' * 81]) {
      expect(normalizePersonName(none), isNull);
    }
    expect(normalizePersonName('x' * 80), 'x' * 80);
  });

  test('every picture is there, and its name fits the Rules', () {
    for (final each in Avatar.values) {
      expect(File(each.asset).existsSync(), isTrue, reason: each.name);
      expect(each.name, matches(r'^[a-z]{1,20}$'));
      expect(Avatar.from(each.name), each);
    }
    expect(Avatar.from('later'), isNull);
    expect(Avatar.from(''), isNull);
    expect(const Person(name: 'a@b.test').toString(), 'Person');
  });
}
