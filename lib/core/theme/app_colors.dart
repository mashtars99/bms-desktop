/// App color palette — Clean light theme based on brand guidelines.
///
/// Uses Pantone-derived colors defined in color_scheme.md.
/// Shared identically between flutter_app and flutter_desktop.
library;

import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ── Primary Color Palette ─────────────────────────────────────────
  static const Color primary = Color(0xFF13294B); // fig-120
  static const Color secondary = Color(0xFF2CC84D); // kiwi-50
  static const Color background = Color(0xfff5f5f5);
  static const Color backgroundAlt = Color(0xFFE8F3F5); // ice-100

  // ── Limited Usage Color Palette ───────────────────────────────────
  static const Color cardamom = Color(0xFFEBE3D8);
  static const Color agave = Color(0xFF00B5CC);
  static const Color dragonfruit = Color(0xFFCE0569);
  static const Color persimmon = Color(0xFFF68D2E);
  static const Color kiwiDark = Color(0xFF00843D); // kiwi-80
  static const Color black = Color(0xFF101820);

  // ── Logo Color ────────────────────────────────────────────────────
  static const Color logoGreen = Color(0xFF43B02A); // bms.

  // ── Surface / Border ──────────────────────────────────────────────
  static const Color border = Color(0xFFD1D5DB);
  static const Color borderLight = Color(0xFFE5E7EB);
  static const Color divider = Color(0xFFE5E7EB);
  static const Color bgElevated = Color(0xFFFFFFFF);
  static const Color bgHover = Color(0xFFF3F4F6);
  static const Color bgCard = Color(0xFFFFFFFF);

  // ── Text ───────────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFF101820); // black
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color textInverse = Color(0xFFFFFFFF);

  // ── Semantic ───────────────────────────────────────────────────────
  static const Color success = Color(0xFF2CC84D); // kiwi-50
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color error = Color(0xFFCE0569); // dragonfruit-70
  static const Color errorBg = Color(0xFFFCE7F3);
  static const Color warning = Color(0xFFF68D2E); // persimmon-50
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color info = Color(0xFF00B5CC); // agave-50
  static const Color infoBg = Color(0xFFCFFAFE);
}
