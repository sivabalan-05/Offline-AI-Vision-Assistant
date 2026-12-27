import 'package:material_ui/material_ui.dart';

/// The colours of the app: turmeric yellow and brinjal purple.
///
/// They sit opposite each other, so text on them is about 11:1 in contrast
/// (the WCAG "AAA" level for low vision is 7:1).
const turmeric = Color(0xFFFFC21A);
const brinjal = Color(0xFF2A0B36);
const paper = Color(0xFFFFFFFF);

/// One pair of colours for a surface. [raised] and [groove] draw the paving relief.
class Ground {
  const Ground(this.floor, this.ink, this.raised, this.groove);

  final Color floor;
  final Color ink;
  final Color raised;
  final Color groove;

  static const day = Ground(turmeric, brinjal, Color(0xFFFFE08A), Color(0xFFB57600));
  static const night = Ground(brinjal, turmeric, Color(0xFF7A4A91), Color(0xFF120218));

  /// The strongest paving: bright shapes on the opposite colour. It marks what works right now.
  Ground get signal => Ground(ink, floor, floor, ink);
}

/// The two grounds in use. In the dark setting they swap places, for eyes that glare hurts.
class Grounds extends InheritedWidget {
  const Grounds({super.key, required this.dark, required super.child});

  final bool dark;

  Ground get main => dark ? Ground.night : Ground.day;
  Ground get other => dark ? Ground.day : Ground.night;

  static Grounds of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Grounds>()!;

  @override
  bool updateShouldNotify(Grounds oldWidget) => dark != oldWidget.dark;
}

/// Material parts we still use (time picker, text field) follow the same colours.
ThemeData themeFor({required bool dark}) {
  final g = dark ? Ground.night : Ground.day;
  return ThemeData(
    fontFamily: 'Anek',
    brightness: dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: g.floor,
    colorScheme: ColorScheme(
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: g.ink,
      onPrimary: g.floor,
      secondary: g.ink,
      onSecondary: g.floor,
      error: g.ink,
      onError: g.floor,
      surface: g.floor,
      onSurface: g.ink,
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: g.ink, selectionColor: g.groove, selectionHandleColor: g.ink),
  );
}
