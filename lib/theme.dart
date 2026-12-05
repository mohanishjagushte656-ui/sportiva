import 'package:flutter/material.dart';

import 'models/athlete.dart';

// ============================================================
// COLORS — carried over from the original Sportiva prototype
// ============================================================

const Color bgColor = Color(0xFF07071A);
const Color cardColor = Color(0xFF151528);
const Color cardColor2 = Color(0xFF1B1B32);
const Color purple = Color(0xFF6C63FF);
const Color deepPurple = Color(0xFF5148D8);
const Color lightPurple = Color(0xFF8B83FF);
const Color green = Color(0xFF45C35A);
const Color amber = Color(0xFFFFB547);
const Color coral = Color(0xFFFF6B6B);

/// Secondary text.
final Color muted = Colors.white.withValues(alpha: .65);

/// Tertiary text / captions.
final Color faint = Colors.white.withValues(alpha: .42);

/// Hairline borders and empty tracks.
final Color hairline = Colors.white.withValues(alpha: .08);

ThemeData buildSportivaTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: purple,
    brightness: Brightness.dark,
  ).copyWith(surface: bgColor, primary: purple);

  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: bgColor,
    fontFamily: 'Roboto',
    colorScheme: scheme,
    useMaterial3: true,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: cardColor2,
      contentTextStyle: const TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: cardColor,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: cardColor,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cardColor,
      hintStyle: TextStyle(color: faint),
      labelStyle: TextStyle(color: muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: purple, width: 1.5),
      ),
    ),
  );
}

// ============================================================
// SHARED WIDGETS
// ============================================================

/// The small purple all-caps label used above every section.
class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const SectionLabel(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text.toUpperCase(),
      style: const TextStyle(
        color: lightPurple,
        fontSize: 12,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      ),
    );
    if (trailing == null) return label;
    return Row(
      children: [
        Expanded(child: label),
        const SizedBox(width: 10),
        trailing!,
      ],
    );
  }
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color = cardColor,
    this.borderColor,
    this.radius = 22,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: borderColor == null
          ? BorderSide.none
          : BorderSide(color: borderColor!),
    );
    return Material(
      color: color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final IconData? icon;
  final double height;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.background = purple,
    this.foreground = Colors.white,
    this.icon,
    this.height = 56,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: Colors.white.withValues(alpha: .10),
          disabledForegroundColor: Colors.white.withValues(alpha: .35),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rounded square icon holder used in list rows.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const IconBadge(this.icon, {super.key, this.color = lightPurple, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(size * .3),
      ),
      child: Icon(icon, color: color, size: size * .5),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;

  const Pill(this.text, {super.key, this.color = lightPurple, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          // Flexible so a long label wraps on a narrow phone or with large
          // system text instead of running off the card.
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Colour for a 0–100 form score.
Color scoreColor(int score) {
  if (score >= 85) return green;
  if (score >= 60) return amber;
  return coral;
}

/// Colour for one technique check; green is reserved for the target range.
Color checkColor(FormCheck c) {
  if (c.inRange) return green;
  if (c.score >= 60) return amber;
  return coral;
}

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const List<String> _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "5 Dec" or "5 Dec 2027" when the year differs from now.
String shortDate(DateTime d, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final base = '${d.day} ${_months[d.month - 1]}';
  return d.year == ref.year ? base : '$base ${d.year}';
}

String weekdayName(DateTime d) => _weekdays[d.weekday - 1];

String monthName(int month) => _months[month - 1];
