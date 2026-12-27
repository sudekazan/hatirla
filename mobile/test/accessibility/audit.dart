import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'contrast.dart';

/// Tasarım Bölüm 16.7'nin ölçütleri.
const double minTarget = 72;
const double minResponseTarget = 96;
const double minTextContrast = 4.5;
const double minGraphicContrast = 3;

/// Dokunulan bir öğe: ekran okuyucu adı ve ekrandaki yeri (dp).
typedef Target = ({String label, Rect rect});

/// Dokunma eylemi olan bütün öğeler.
List<Target> tapTargets(WidgetTester t) {
  final out = <Target>[];
  void visit(SemanticsNode node, Matrix4 parent) {
    final transform = parent.clone();
    if (node.transform case final own?) transform.multiply(own);
    final data = node.getSemanticsData();
    if (data.hasAction(SemanticsAction.tap)) {
      out.add((
        label: data.label,
        rect: MatrixUtils.transformRect(transform, node.rect),
      ));
    }
    node.visitChildren((child) {
      visit(child, transform);
      return true;
    });
  }

  final owner = t.binding.renderViews.single.owner!.semanticsOwner!;
  visit(owner.rootSemanticsNode!, Matrix4.identity());
  return out;
}

bool _opaque(Color? c) => c != null && c.a == 1;

/// [e] öğesinin arkasındaki ilk opak renk ([e]'nin kendisi hariç).
Color _background(Element e) {
  Color? found;
  e.visitAncestorElements((a) {
    final color = switch (a.widget) {
      Material(:final color, :final type)
          when type != MaterialType.transparency =>
        color,
      DecoratedBox(:final BoxDecoration decoration) => decoration.color,
      ColoredBox(:final color) => color,
      _ => null,
    };
    if (_opaque(color)) found = color;
    return found == null;
  });
  return found ?? Colors.white;
}

/// Görünen simge, yazı ve çerçevelerden kontrastı düşük olanlar.
List<String> contrastProblems(WidgetTester t) {
  final out = <String>[];
  void need(double limit, String what, Color? color, Color background) {
    if (color == null || color.a == 0) return;
    final ratio = contrastRatio(
      Color.alphaBlend(color, background),
      background,
    );
    if (ratio < limit) {
      out.add('kontrast: $what ${ratio.toStringAsFixed(2)}, en az $limit');
    }
  }

  for (final e in t.allElements.toList()) {
    switch (e.widget) {
      case Icon(:final color, :final icon):
        final used = color ?? IconTheme.of(e).color;
        need(minGraphicContrast, 'simge $icon', used, _background(e));
      case Text(:final style, :final data):
        final used = DefaultTextStyle.of(e).style.merge(style).color;
        need(minTextContrast, 'yazı "$data"', used, _background(e));
      case Material(:final OutlinedBorder shape)
          when shape.side.style != BorderStyle.none:
        need(minGraphicContrast, 'çerçeve', shape.side.color, _background(e));
      case DecoratedBox(:final BoxDecoration decoration):
        if (decoration.border case final Border border?) {
          need(minGraphicContrast, 'çerçeve', border.top.color, _background(e));
        }
      default:
    }
  }
  return out.toSet().toList();
}

/// Ekranın bütün ölçütlerdeki eksikleri; sorun yoksa boş liste.
///
/// [sized]: ekran okuyucuya görünmeyen (tepki süresi için ham dokunuş dinleyen)
/// öğeler ve en küçük kenarları.
List<String> audit(WidgetTester t, {Map<Finder, double> sized = const {}}) {
  final out = <String>[];
  final error = t.takeException();
  if (error != null) out.add('taşma: $error');
  final screen = Offset.zero & t.view.physicalSize / t.view.devicePixelRatio;

  void checkRect(String name, Rect r, double limit) {
    if (r.width < limit - 0.01 || r.height < limit - 0.01) {
      final w = r.width.toStringAsFixed(1), h = r.height.toStringAsFixed(1);
      out.add('hedef: $name $w×$h dp, en az $limit');
    }
    if (screen.expandToInclude(r) != screen) out.add('ekran dışı: $name $r');
  }

  for (final target in tapTargets(t)) {
    if (target.label.trim().isEmpty) out.add('ad: ${target.rect} adsız');
    checkRect('"${target.label}"', target.rect, minTarget);
  }
  sized.forEach((finder, limit) {
    if (finder.evaluate().isEmpty) out.add('bulunamadı: $finder');
    for (final e in finder.evaluate().toList()) {
      checkRect(
        '$finder',
        t.getRect(find.byElementPredicate((x) => x == e)),
        limit,
      );
    }
  });
  out.addAll(contrastProblems(t));
  final texts = find.byType(Text).evaluate().length;
  if (texts > 0) out.add('yazı: katılımcı ekranında $texts yazı var');
  return out;
}
