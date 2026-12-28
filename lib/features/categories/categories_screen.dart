import 'package:material_ui/material_ui.dart';

import '../../ui/head.dart';
import '../books/book_gate.dart';
import 'category_list.dart';

/// The categories of a book, to add and change them.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key, required this.ledgerId});

  final String ledgerId;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    builder: (account, book) => SheetPage(
      title: 'Categories',
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: SheetPage.formWidth),
          child: CategoryList((account, book.id)),
        ),
      ),
    ),
  );
}
