import 'package:material_ui/material_ui.dart';

/// Dark letters, for bright glass and for the light look.
const deep = Color(0xFF0A1B2A);
const white = Color(0xFFFFFFFF);

/// Light look or dark look, and the colour of the letters in it.
class Skin extends InheritedWidget {
  const Skin({super.key, required this.dark, required super.child});

  final bool dark;

  /// Letters on the sea and on dim glass. On lit glass they are always [deep].
  Color get ink => dark ? white : deep;

  /// The opposite of [ink], for a tick inside a filled circle.
  Color get paper => dark ? deep : white;

  static Skin of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Skin>()!;

  @override
  bool updateShouldNotify(Skin oldWidget) => dark != oldWidget.dark;
}

/// The letters are the ones that each device normally uses: San Francisco, Roboto or Segoe.
TextStyle letters(double size, {FontWeight weight = FontWeight.w600, double height = 1.15, Color? color}) => TextStyle(
      fontSize: size,
      fontWeight: weight,
      height: height,
      color: color,
      letterSpacing: size >= 34 ? size * -0.02 : 0,
      leadingDistribution: TextLeadingDistribution.even,
    );

/// Material parts that we still use (time picker, text field, page changes) follow the same colours.
ThemeData themeFor({required bool dark}) {
  final ink = dark ? white : deep;
  final paper = dark ? const Color(0xFF14283A) : const Color(0xFFF2F6F9);
  return ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: dark ? const Color(0xFF1C3247) : const Color(0xFFB9D0DE),
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3F7396), brightness: dark ? Brightness.dark : Brightness.light)
        .copyWith(primary: ink, onPrimary: paper, surface: paper, onSurface: ink),
    textSelectionTheme: TextSelectionThemeData(cursorColor: ink, selectionHandleColor: ink),
    // The iPhone keeps its own page change, with the swipe from the edge that goes back.
    pageTransitionsTheme:
        const PageTransitionsTheme(builders: {TargetPlatform.android: _Fade(), TargetPlatform.windows: _Fade()}),
  );
}

/// The next screen appears softly over the same sea.
class _Fade extends PageTransitionsBuilder {
  const _Fade();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      MediaQuery.disableAnimationsOf(context)
          ? child
          : FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut), child: child);
}
