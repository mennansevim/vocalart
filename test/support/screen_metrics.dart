import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/ui/kit.dart';

/// Counts what one drawn screen asks of the reader, for the picture tours:
/// page length, words, touch areas, primary buttons, small type and tracked
/// capital labels. Render measurements only; they say nothing about how a
/// real person gets on with the screen.
class ScreenMetrics {
  ScreenMetrics(this.dir);
  final String dir;
  final _rows = <Map<String, Object?>>[];

  /// Call right after the picture named [shot] is taken; needs semantics on.
  void add(WidgetTester tester, String shot) {
    final view = tester.view;
    final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio);
    var words = 0, caps = 0;
    double? smallest;
    final sizes = <double>{};
    final capsTexts = <String>[];
    final (paragraphs, pages) = _painted(tester, screen);
    for (final p in paragraphs) {
      final text = p.text.toPlainText(includePlaceholders: false).trim();
      // Icon fonts draw private-use glyphs: not words.
      if (text.isEmpty || text.runes.every((r) => r >= 0xE000)) continue;
      final style = _styleOf(p.text);
      final size = (style?.fontSize ?? 14).toDouble();
      sizes.add(size);
      if (smallest == null || size < smallest) smallest = size;
      words += text.split(RegExp(r'\s+')).where((w) => w.length > 1).length;
      final letters = text.replaceAll(RegExp(r'[^A-Za-zÇĞİÖŞÜçğıöşü]'), '');
      if (letters.length > 3 &&
          !RegExp('[a-zçğıöşü]').hasMatch(letters) &&
          (style?.letterSpacing ?? 0) >= 0.8) {
        caps++;
        capsTexts.add(text);
      }
    }
    final (targets, small, smallNames) = _targets(tester, screen, pages);
    final primary = find.byType(BigButton).hitTestable().evaluate().length;
    _rows.add({
      'shot': shot,
      'screens': _length(tester),
      'words': words,
      'capsLabels': caps,
      'targets': targets,
      'smallTargets': small,
      'primary': primary,
      'fontSizes': sizes.length,
      'smallestFont': smallest,
      if (capsTexts.isNotEmpty) 'caps': capsTexts,
      if (smallNames.isNotEmpty) 'small': smallNames,
    });
  }

  void write(String name) => File(
    '$dir/$name',
  ).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(_rows));

  /// How many screens long the page is (1 = everything fits).
  static double _length(WidgetTester tester) {
    final lists = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .hitTestable();
    if (lists.evaluate().isEmpty) return 1;
    final pos = tester.state<ScrollableState>(lists.last).position;
    if (!pos.hasContentDimensions || pos.viewportDimension == 0) return 1;
    final all = pos.maxScrollExtent + pos.viewportDimension;
    return double.parse((all / pos.viewportDimension).toStringAsFixed(2));
  }

  /// The paragraphs a reader can see now, and the frames of the vertical
  /// pages around them. Hidden tabs, covered routes and lines scrolled out of
  /// their page are left out.
  static (List<RenderParagraph>, List<Rect>) _painted(
    WidgetTester tester,
    Rect screen,
  ) {
    final found = <RenderParagraph>[];
    final pages = <Rect>[];
    Rect rectOf(RenderBox b) =>
        MatrixUtils.transformRect(b.getTransformTo(null), Offset.zero & b.size);
    void visit(RenderObject o, Rect clip) {
      if (o is RenderOpacity && o.opacity == 0) return;
      if (o is RenderAnimatedOpacity && o.opacity.value == 0) return;
      if (o is RenderParagraph) {
        if (o.hasSize && !o.size.isEmpty && clip.contains(rectOf(o).center)) {
          found.add(o);
        }
      }
      var inner = clip;
      final name = '${o.runtimeType}';
      if (o is RenderBox && o.hasSize && name.contains('Viewport')) {
        final frame = rectOf(o);
        inner = clip.intersect(frame);
        if (inner.width <= 0 || inner.height <= 0) return;
        if (frame.height > 120) pages.add(frame);
      }
      // These three draw only some of their children.
      final partial =
          o is RenderIndexedStack ||
          o is RenderOffstage ||
          name.contains('Theater');
      void next(RenderObject c) => visit(c, inner);
      partial ? o.visitChildrenForSemantics(next) : o.visitChildren(next);
    }

    for (final view in tester.binding.renderViews) {
      visit(view, screen);
    }
    return (found, pages);
  }

  static TextStyle? _styleOf(InlineSpan span) {
    TextStyle? style;
    span.visitChildren((s) {
      if (s is TextSpan && (s.text ?? '').trim().isNotEmpty) {
        style = (span.style ?? const TextStyle()).merge(s.style);
        return false;
      }
      return true;
    });
    return style ?? span.style;
  }

  /// Everything a tap can hit, and what is under 44 pt in either direction.
  /// Areas cut by the edge of the screen or of their page are left out.
  static (int, int, List<String>) _targets(
    WidgetTester tester,
    Rect screen,
    List<Rect> pages,
  ) {
    var all = 0, small = 0;
    final names = <String>[];
    final ratio = tester.view.devicePixelRatio;
    for (final view in tester.binding.renderViews) {
      final root = view.owner?.semanticsOwner?.rootSemanticsNode;
      if (root == null) continue;
      void visit(SemanticsNode node, Matrix4 to) {
        final here = node.transform == null
            ? to
            : to.multiplied(node.transform!);
        final d = node.getSemanticsData();
        if (d.hasAction(SemanticsAction.tap) &&
            !d.flagsCollection.isHidden &&
            d.flagsCollection.isEnabled != Tristate.isFalse) {
          final r = MatrixUtils.transformRect(here, node.rect);
          final at = Rect.fromLTRB(
            r.left / ratio,
            r.top / ratio,
            r.right / ratio,
            r.bottom / ratio,
          );
          if (screen.contains(at.center)) {
            all++;
            final cut =
                at.top <= 0 ||
                at.left <= 0 ||
                at.bottom >= screen.bottom ||
                at.right >= screen.right ||
                pages.any(
                  (p) =>
                      (at.top - p.top).abs() < 1 ||
                      (at.bottom - p.bottom).abs() < 1,
                );
            if (!cut && (at.width < 43.9 || at.height < 43.9)) {
              small++;
              final name = d.label.isEmpty ? d.tooltip : d.label;
              names.add(
                '${name.replaceAll('\n', ' ')} '
                '${at.width.round()}x${at.height.round()}',
              );
            }
          }
        }
        node.visitChildren((c) {
          visit(c, here);
          return true;
        });
      }

      visit(root, Matrix4.identity());
    }
    return (all, small, names);
  }
}
