import 'package:flutter/material.dart';

/// Shadow tokens. Originally the Web Admin's `--shadow-card`,
/// `--shadow-card-hover` and `--shadow-float`; the 2026-10 refresh softens
/// them into wide, navy-tinted glows (navy900 #0B1730 at low alpha, never a
/// new colour) so cards float on the page instead of sitting on a hairline.
class AppShadows {
  AppShadows._();

  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x0A0C3B2E), blurRadius: 3, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x140C3B2E), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8),
  ];

  static const List<BoxShadow> cardHover = [
    BoxShadow(color: Color(0x1F0C3B2E), blurRadius: 28, offset: Offset(0, 12), spreadRadius: -8),
    BoxShadow(color: Color(0x0F0C3B2E), blurRadius: 6, offset: Offset(0, 2), spreadRadius: -2),
  ];

  static const List<BoxShadow> float = [
    BoxShadow(color: Color(0x2E0C3B2E), blurRadius: 32, offset: Offset(0, 12), spreadRadius: -8),
  ];
}
