import 'package:flutter/material.dart';

const forest = Color(0xFF205C40),
    beige = Color(0xFFF5EBDD),
    ink = Color(0xFF252525);

IconData placeCategoryIcon(String category) => switch (category) {
  'memory' => Icons.photo_camera_outlined,
  'park' => Icons.park_outlined,
  'cafe' => Icons.local_cafe_outlined,
  'restaurant' => Icons.restaurant_outlined,
  'civic' => Icons.account_balance_outlined,
  'shopping' => Icons.shopping_cart_outlined,
  'stay' => Icons.bed_outlined,
  'hospital' => Icons.local_hospital_outlined,
  _ => Icons.pets_outlined,
};
const paper = Color(0xFFFFFEFB),
    canvas = Color(0xFFF6F8F5),
    mist = Color(0xFFEDF4EC),
    mutedInk = Color(0xFF5E6B61),
    hairline = Color(0xFFE2E9E1);

const controlBorder = Color(0xFF768479),
    successTone = forest,
    warningTone = Color(0xFF805615),
    errorTone = Color(0xFFA12D2D);

abstract final class AppSpace {
  static const xs = 4.0,
      sm = 8.0,
      md = 12.0,
      lg = 16.0,
      page = 20.0,
      xl = 24.0,
      section = 32.0;
}

abstract final class AppRadius {
  static const control = 18.0, card = 18.0, room = 26.0, sheet = 24.0;
}

abstract final class AppIconSize {
  static const small = 18.0, inline = 20.0, standard = 24.0, feature = 28.0;
}

/// Keeps short Korean filter captions readable during web font fallback too.
class AppChipLabel extends StatelessWidget {
  final String text;
  const AppChipLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      minWidth:
          MediaQuery.textScalerOf(
            context,
          ).scale(Theme.of(context).chipTheme.labelStyle?.fontSize ?? 13) *
          text.runes.length,
    ),
    child: Text(text, softWrap: false, textAlign: TextAlign.center),
  );
}

AnimationStyle modalMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? AnimationStyle.noAnimation
    : const AnimationStyle(
        duration: Duration(milliseconds: 240),
        reverseDuration: Duration(milliseconds: 180),
      );

class _WalkingPageTransition extends PredictiveBackPageTransitionsBuilder {
  const _WalkingPageTransition();
  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);
}

ThemeData mungcationTheme() {
  final base = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: canvas,
    colorScheme: ColorScheme.fromSeed(
      seedColor: forest,
      primary: forest,
      secondary: const Color(0xFF596B55),
      error: errorTone,
      surface: paper,
    ),
  );
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.control),
  );
  return base.copyWith(
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _WalkingPageTransition(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    iconTheme: const IconThemeData(size: AppIconSize.standard, color: forest),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium!.copyWith(
        fontSize: 25,
        height: 1.3,
        fontWeight: FontWeight.w700,
        letterSpacing: -.6,
        color: ink,
      ),
      titleLarge: base.textTheme.titleLarge!.copyWith(
        fontSize: 20,
        height: 1.35,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleMedium: base.textTheme.titleMedium!.copyWith(
        fontSize: 16,
        height: 1.4,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      bodyMedium: base.textTheme.bodyMedium!.copyWith(
        fontSize: 14,
        height: 1.5,
        color: ink,
      ),
      bodySmall: base.textTheme.bodySmall!.copyWith(
        fontSize: 12,
        height: 1.5,
        color: mutedInk,
      ),
      labelLarge: base.textTheme.labelLarge!.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: forest,
      ),
    ),
    cardTheme: CardThemeData(
      color: paper,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: const BorderSide(color: hairline),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: rounded,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: rounded,
        side: const BorderSide(color: controlBorder),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: paper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(color: mutedInk, fontSize: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        borderSide: const BorderSide(color: controlBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        borderSide: const BorderSide(color: controlBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        borderSide: const BorderSide(color: forest, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: paper,
      selectedColor: mist,
      side: const BorderSide(color: controlBorder),
      shape: const StadiumBorder(),
      labelStyle: base.textTheme.labelLarge!.copyWith(
        fontSize: 13,
        color: forest,
        fontWeight: FontWeight.w500,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    ),
    dividerTheme: const DividerThemeData(color: hairline, thickness: 1),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      indicatorColor: mist,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? forest : mutedInk,
        ),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: canvas,
      surfaceTintColor: Colors.transparent,
      foregroundColor: ink,
      elevation: 0,
      centerTitle: false,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
    ),
  );
}

void feedback(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
Future<bool> saveAction(
  BuildContext context,
  Future<bool> Function() action,
) async {
  try {
    return await action();
  } catch (_) {
    if (context.mounted)
      feedback(context, '저장하지 못했어요. 저장 공간을 확인하고 다시 시도해 주세요.');
    return false;
  }
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String action = '확인',
}) async =>
    await showDialog<bool>(
      context: context,
      animationStyle: modalMotion(context),
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
String dateLabel(DateTime date) =>
    '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
String durationLabel(int seconds) => '${seconds ~/ 60}분 ${seconds % 60}초';
