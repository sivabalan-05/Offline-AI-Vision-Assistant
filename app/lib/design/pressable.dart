import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../device/device.dart';
import '../speech.dart';

/// An area that a finger, a key or a screen reader can press. How it looks is decided by [builder].
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.lines, required this.onTap, required this.builder, this.hint, this.selected});

  /// Its name for the screen reader. The drawing inside is hidden from it.
  final List<Line> lines;
  final Line? hint;
  final bool? selected;
  final VoidCallback onTap;
  final Widget Function(BuildContext context, {required bool down, required bool focused}) builder;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  bool _focused = false;

  void _press(bool down) => setState(() => _down = down);

  /// With a keyboard and no screen reader, the app itself says where you are.
  void _onFocus(bool on) {
    if (on && onComputer && !readerOn) App.read(context).voice.say(widget.lines);
  }

  @override
  Widget build(BuildContext context) {
    final app = App.of(context);
    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      label: app.label(widget.lines),
      hint: widget.hint == null ? null : app.label([widget.hint!]),
      localeForSubtree: app.labelLang.locale,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        onFocusChange: _onFocus,
        onShowFocusHighlight: (on) => setState(() => _focused = on),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: widget.onTap,
          child: ExcludeSemantics(child: widget.builder(context, down: _down, focused: _focused)),
        ),
      ),
    );
  }
}

/// A text on the screen. The eye sees English, the screen reader gets the language of the voice.
class Spoken extends StatelessWidget {
  const Spoken(this.lines, {super.key, this.title = false, required this.child});

  final List<Line> lines;

  /// The title of a screen is read out by the screen reader when the screen opens.
  final bool title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final app = App.of(context);
    return Semantics(
      container: true,
      header: title,
      namesRoute: title && defaultTargetPlatform != TargetPlatform.iOS, // VoiceOver goes to the title by itself
      label: app.label(lines),
      localeForSubtree: app.labelLang.locale,
      excludeSemantics: true,
      child: child,
    );
  }
}
