import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// What can be read or pressed and lies under the bars of the device, such as the time or
/// the bar to go home. Whatever scrolls is looked at where it begins and where it ends,
/// because on the way it may pass below the lower bar.
Future<List<String>> underTheBars(WidgetTester tester, EdgeInsets bars) async {
  final found = <String>{..._now(tester, bars, atEnd: false)};
  final moved = <ScrollPosition, double>{};
  for (final element in find.byType(Scrollable).hitTestable().evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis == Axis.vertical &&
        position.maxScrollExtent > position.pixels) {
      moved[position] = position.pixels;
    }
  }
  for (final position in moved.keys) {
    // A list that builds its rows late learns its length on the way.
    for (var i = 0; i < 20; i++) {
      final end = position.maxScrollExtent;
      position.jumpTo(end);
      await tester.pump();
      if (position.maxScrollExtent == end) break;
    }
  }
  await tester.pumpAndSettle();
  found.addAll(_now(tester, bars, atEnd: true));
  moved.forEach((position, pixels) => position.jumpTo(pixels));
  await tester.pumpAndSettle();
  return found.toList();
}

Iterable<String> _now(
  WidgetTester tester,
  EdgeInsets bars, {
  required bool atEnd,
}) sync* {
  final screen =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  final free = bars.deflateRect(screen);
  bool isButton(Widget widget) => switch (widget) {
    InkResponse(onTap: != null) => true,
    GestureDetector(onTap: != null) => true,
    EditableText() => true,
    _ => false,
  };
  for (final (kind, finder) in [
    ('text', find.byType(RichText)),
    ('button', find.byWidgetPredicate(isButton)),
  ]) {
    for (final element in finder.hitTestable().evaluate()) {
      final box = element.renderObject! as RenderBox;
      final area = _visible(box);
      // What stands behind a dialog reaches every edge.
      if (area == null ||
          area.width >= screen.width && area.height >= screen.height) {
        continue;
      }
      final words = _words(element);
      // Icons are text to Flutter as well.
      String where(String edge) =>
          '$kind "$words" $edge ${area.left.round()},${area.top.round()},'
          '${area.right.round()},${area.bottom.round()}${atEnd ? ' at the end' : ''}';
      if (area.top < free.top - 0.5) yield where('under the upper bar');
      if (area.left < free.left - 0.5) yield where('under the left bar');
      if (area.right > free.right + 0.5) yield where('under the right bar');
      if (area.bottom > free.bottom + 0.5 && !_canScrollOn(element)) {
        yield where('under the lower bar');
      }
    }
  }
}

bool _canScrollOn(Element element) {
  var can = false;
  element.visitAncestorElements((ancestor) {
    if (ancestor case StatefulElement(state: final ScrollableState state)
        when state.position.axis == Axis.vertical &&
            state.position.pixels < state.position.maxScrollExtent - 0.5) {
      can = true;
    }
    return !can;
  });
  return can;
}

/// The part of [box] that is not cut off by what it stands in.
Rect? _visible(RenderBox box) {
  var area = MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
  RenderObject child = box;
  for (var parent = box.parent; parent != null; parent = parent.parent) {
    final clip = parent.describeApproximatePaintClip(child);
    if (clip != null) {
      area = area.intersect(
        MatrixUtils.transformRect(parent.getTransformTo(null), clip),
      );
    }
    child = parent;
  }
  return area.width <= 0 || area.height <= 0 ? null : area;
}

String _words(Element element) {
  final words = <String>[];
  void look(Element element) {
    if (element.widget case final RichText text) {
      words.add(text.text.toPlainText());
    }
    element.visitChildren(look);
  }

  look(element);
  final all = words.join(' ').replaceAll('\n', ' ');
  return all.length > 40 ? '${all.substring(0, 40)}…' : all;
}
