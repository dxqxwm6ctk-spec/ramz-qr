import 'package:flutter/material.dart';

import '../data/brand_kit.dart';
import 'design_doc.dart';

/// يلبّس التصميم هوية العلامة: الخلفية بألوانها، العناوين بخطها،
/// والشعار فوق (إذا مش موجود). بيرجّع true إذا تغيّر اشي.
bool applyBrandTo(DesignDoc d, {BrandKit? kit}) {
  final b = kit ?? BrandKit.instance;
  if (!b.isSet) return false;
  final pal = b.palette;
  d.bg = BgKind.gradient;
  d.c1 = pal.bg.toARGB32();
  d.c2 = (pal.bg2 ?? pal.bg).toARGB32();
  // أكبر نص هو العنوان: بياخد خط العلامة ولونها الثاني.
  DesignLayer? title;
  for (final l in d.layers) {
    if (l.kind != LayerKind.text) continue;
    if (title == null || l.size > title.size) title = l;
  }
  for (final l in d.layers) {
    if (l.kind == LayerKind.text) {
      l.color = (l == title ? pal.accent : pal.text).toARGB32();
      if (l == title) l.font = b.font;
    } else if (l.kind == LayerKind.shape || l.kind == LayerKind.sticker) {
      l.color = pal.accent.toARGB32();
    }
  }
  final hasLogo = d.layers.any((l) => l.kind == LayerKind.image && l.image == b.logo);
  if (b.logo != null && !hasLogo) {
    d.layers.add(DesignLayer(
      id: newLayerId(),
      kind: LayerKind.image,
      y: 0.08,
      w: 0.16,
      h: 0.16,
      image: b.logo,
      radius: 0.5,
    ));
  }
  return true;
}

/// ألوان العلامة أول شي بلوحة الألوان بالمحرر.
List<Color> brandSwatches() {
  final b = BrandKit.instance;
  if (!b.isSet) return const [];
  final p = b.palette;
  return [b.primary, b.secondary, p.accent2];
}
