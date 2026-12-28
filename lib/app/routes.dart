import '../domain/entry_event.dart' show PaymentMode;
import '../domain/money.dart' show Direction;

abstract final class Routes {
  static const loading = '/loading';
  static const signIn = '/sign-in';
  static const verifyEmail = '/verify-email';
  static const sessionError = '/session-error';
  static const books = '/books';
  static const newBook = '/books/new';
  static const newGroup = '/books/new?kind=group';
  static const join = '/books/join';
  static const unsent = '/books/unsent';
  static const account = '/books/account';
  static const erase = '/books/account/delete';

  static String book(String ledgerId) => '/books/open/$ledgerId';
  static String members(String ledgerId) => '${book(ledgerId)}/members';
  static String invite(String ledgerId) => '${book(ledgerId)}/invite';
  static String categories(String ledgerId) => '${book(ledgerId)}/categories';
  static String distribution(String ledgerId, {DateTime? month}) => Uri(
    path: '${book(ledgerId)}/distribution',
    queryParameters: month == null
        ? null
        : {'month': '${month.year}-${'${month.month}'.padLeft(2, '0')}-01'},
  ).toString();

  /// The entries made in cash, through the bank and so on, and a way to add one.
  static String money(String ledgerId, PaymentMode mode) =>
      '${book(ledgerId)}/account/${mode.name}';

  /// Takes the filter along, which is not part of the address.
  static String history(String ledgerId) => '${book(ledgerId)}/history';
  static String manage(String ledgerId) => '${book(ledgerId)}/manage';

  /// What is already known about the entry can be given along.
  static String newEntry(
    String ledgerId, {
    Direction? direction,
    PaymentMode? mode,
  }) => Uri(
    path: '${book(ledgerId)}/new',
    queryParameters: direction == null && mode == null
        ? null
        : {'type': ?direction?.name, 'by': ?mode?.name},
  ).toString();
  static String entry(String ledgerId, String entryId) =>
      '${book(ledgerId)}/entry/$entryId';
  static String editEntry(String ledgerId, String entryId) =>
      '${entry(ledgerId, entryId)}/edit';
}
