import 'package:flutter/material.dart';

import '../l10n.dart';
import '../posters/poster_templates.dart';
import 'design_doc.dart';

/// تصميم مثال (للمعاينة والاختبارات): بوستر افتتاح فيه كل أنواع الطبقات.
DesignDoc sampleOpeningDesign(String itemId, {PosterSize size = PosterSize.story}) {
  final ar = !isEn;
  return DesignDoc(
    size: size,
    bg: BgKind.gradient,
    c1: const Color(0xFF1B1446).toARGB32(),
    c2: const Color(0xFF6A2C91).toARGB32(),
    angle: 0.75,
    layers: [
      DesignLayer(
          id: 'blob',
          kind: LayerKind.shape,
          shape: ShapeKind.circle,
          x: 0.86,
          y: 0.1,
          w: 0.7,
          h: 0.7,
          opacity: 0.22,
          color: 0xFFFF5C8A),
      DesignLayer(
          id: 'blob2',
          kind: LayerKind.shape,
          shape: ShapeKind.circle,
          x: 0.08,
          y: 0.9,
          w: 0.5,
          h: 0.5,
          opacity: 0.18,
          color: 0xFFC6F432),
      DesignLayer(
          id: 'kicker',
          kind: LayerKind.text,
          y: 0.11,
          w: 0.8,
          text: ar ? 'مقهى رَمز' : 'Ramz Cafe',
          font: 'Amiri',
          size: 0.075,
          color: 0xFFF5EBDD),
      DesignLayer(
          id: 'title',
          kind: LayerKind.text,
          y: 0.2,
          w: 0.9,
          text: ar ? 'افتتاح الفرع الجديد' : 'Grand opening',
          font: 'Lalezar',
          size: 0.11,
          color: 0xFFC6F432),
      DesignLayer(
          id: 'star',
          kind: LayerKind.sticker,
          icon: 2,
          x: 0.86,
          y: 0.33,
          w: 0.14,
          h: 0.14,
          rot: 0.3,
          color: 0xFFFFD54A),
      DesignLayer(
          id: 'qr',
          kind: LayerKind.qr,
          y: 0.5,
          w: 0.54,
          h: 0.54,
          itemId: itemId,
          radius: 0.08),
      DesignLayer(
          id: 'pill',
          kind: LayerKind.shape,
          shape: ShapeKind.pill,
          y: 0.71,
          w: 0.6,
          h: 0.12,
          rot: -0.05,
          color: 0xFFFF5C8A),
      DesignLayer(
          id: 'deal',
          kind: LayerKind.text,
          y: 0.708,
          w: 0.6,
          rot: -0.05,
          text: ar ? 'خصم ٢٠٪ أول أسبوع' : '20% off, first week',
          size: 0.055,
          color: 0xFFFFFFFF),
      DesignLayer(
          id: 'line',
          kind: LayerKind.shape,
          shape: ShapeKind.line,
          y: 0.8,
          w: 0.2,
          h: 0.008,
          color: 0x66FFFFFF),
      DesignLayer(
          id: 'foot',
          kind: LayerKind.text,
          y: 0.86,
          w: 0.85,
          text: ar
              ? 'امسح الرمز وشوف المنيو والموقع\nالجمعة ٥ مساءً، عبدون'
              : 'Scan for the menu and location\nFriday 5 PM, Abdoun',
          size: 0.042,
          bold: false,
          color: 0xFFF3F5F0),
    ],
  );
}
