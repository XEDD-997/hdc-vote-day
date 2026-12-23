import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

// Club HDC colours, taken from the logo: teal shield, mint mark, cream edge.
// Each voting stage has its own colour: pledged = gold, arrived = blue,
// voted = HDC teal.
const brand = Color(0xFF0A6755);
const brandSoft = Color(0xFFDDF2EB);
const brandDeep = Color(0xFF0A3526);
const brandDeepLight = Color(0xFF0E5440);
const mint = Color(0xFF3FCEA1);
const gold = Color(0xFFE3C77F);
const goldSoft = Color(0xFFFBF3DE);
const goldInk = Color(0xFF7A5C14);
const ink = Color(0xFF12291F);
const muted = Color(0xFF5B6B65);
const faint = Color(0xFF93A39D);
const line = Color(0xFFE1E8E5);
const pageBg = Color(0xFFEEF3F1);
const arrivedBlue = Color(0xFF2F7FE0);
const arrivedSoft = Color(0xFFE2EDFC);
const lagoon = Color(0xFF13A05A);
const lagoonSoft = Color(0xFFDDF5E8);
const coral = Color(0xFFE5484D);
const coralSoft = Color(0xFFFDE8E8);
const amber = Color(0xFFD97A00);
const amberSoft = Color(0xFFFFF0DB);
const violet = Color(0xFF6E56CF);
const violetSoft = Color(0xFFEEEAFB);

const fontFamily = 'Jakarta';
const tabular = [FontFeature.tabularFigures()];

TextStyle txt(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color color = ink,
  double? height,
  double? spacing,
}) =>
    TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: spacing,
    );

TextStyle numStyle(double size, {Color color = ink, FontWeight? weight}) =>
    TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight ?? FontWeight.w800,
      color: color,
      height: 1.0,
      letterSpacing: -0.5,
      fontFeatures: tabular,
    );

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: brand).copyWith(
    primary: brand,
    onPrimary: Colors.white,
    secondary: mint,
    onSecondary: ink,
    primaryContainer: mint,
    onPrimaryContainer: ink,
    surface: Colors.white,
    onSurface: ink,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: fontFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: pageBg,
    dividerColor: line,
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: mint,
      surfaceTintColor: Colors.transparent,
      height: 70,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => txt(
          12,
          weight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? ink : muted,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brandDeep,
      contentTextStyle: txt(14, color: Colors.white),
      actionTextColor: mint,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: brand,
        foregroundColor: Colors.white,
        textStyle: txt(15, weight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        textStyle: txt(15, weight: FontWeight.w700),
        side: const BorderSide(color: line, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      ),
    ),
  );
}

/// Rounded white text-field style used across the app.
InputDecoration field({
  String? label,
  String? hint,
  IconData? icon,
  Widget? suffix,
}) {
  const edge = BorderSide(color: line, width: 1.2);
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: txt(14, color: muted),
    hintStyle: txt(14.5, color: faint),
    prefixIcon: icon == null ? null : Icon(icon, color: muted, size: 21),
    suffixIcon: suffix,
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: edge,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: edge,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: brand, width: 1.6),
    ),
  );
}

/// Small rounded marker used on rows (Pledged, Arrived 10:42, Request...).
class Tag extends StatelessWidget {
  const Tag({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
    this.icon,
  });

  final String label;
  final Color bg;
  final Color fg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: fontFamily,
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFeatures: tabular,
            ),
          ),
        ],
      ),
    );
  }
}

String two(int n) => n.toString().padLeft(2, '0');

String formatTime(int? ms) {
  if (ms == null) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${two(d.hour)}:${two(d.minute)}';
}

String formatDateTime(int? ms) {
  if (ms == null) return '—';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.day}/${d.month} ${two(d.hour)}:${two(d.minute)}';
}

/// "T16 — Main Hall" -> "T16", "Box 1" -> "1".
String shortBox(String box) {
  if (box.isEmpty) return '';
  if (box.contains('—')) return box.split('—').first.trim();
  final parts = box.trim().split(' ');
  return parts.last;
}
