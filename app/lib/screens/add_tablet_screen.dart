import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/palette.dart';
import '../design/slab.dart';
import '../design/type.dart';
import '../device/device.dart';
import '../speech.dart';
import '../words.dart';
import 'page_frame.dart';

/// Doctors here write tablets as "1-0-1": morning yes, noon no, night yes.
/// This screen is that same line, with one large part for each.
class AddTabletScreen extends StatefulWidget {
  const AddTabletScreen({super.key});

  @override
  State<AddTabletScreen> createState() => _AddTabletScreenState();
}

class _AddTabletScreenState extends State<AddTabletScreen> {
  final _name = TextEditingController();
  final _times = [8 * 60, 13 * 60, 20 * 60];
  final _on = [true, false, true];
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _turn(int part) {
    setState(() => _on[part] = !_on[part]);
    if (readerOn) return; // a screen reader says "selected" by itself
    App.read(context).voice.say([
      Line(Words.dayParts[part]),
      _on[part] ? Line(Words.clock(_times[part])) : const Line(Words.removed),
    ]);
  }

  Future<void> _changeTime(int part) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _times[part] ~/ 60, minute: _times[part] % 60),
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (picked != null && mounted) setState(() => _times[part] = picked.hour * 60 + picked.minute);
  }

  Future<void> _save() async {
    final app = App.read(context);
    final name = _name.text.trim();
    // A set, in case two parts were changed to the same time.
    final times = {for (var i = 0; i < 3; i++) if (_on[i]) _times[i]}.toList();
    if (name.isEmpty || times.isEmpty) {
      setState(() => _problem = name.isEmpty ? Words.nameMissing : Words.timeMissing);
      unawaited(app.pulse.care());
      unawaited(app.say(_problem!));
      return;
    }
    final navigator = Navigator.of(context);
    final willRemind = await app.addTablet(name, times);
    unawaited(app.say(willRemind ? Words.saved : Words.savedNoReminder));
    if (willRemind) {
      navigator.pop();
    } else if (mounted) {
      setState(() => _problem = Words.savedNoReminder);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = Grounds.of(context).main.ink;
    final savedAlready = _problem == Words.savedNoReminder;
    final line = BorderSide(color: ink, width: 3);
    return PageFrame(
      title: const Line(Words.addTablet),
      action: savedAlready ? null : Words.save,
      onAction: savedAlready ? null : _save,
      last: Words.tabletTimes,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: TextField(
            controller: _name,
            style: anek(32, weight: 600, color: ink),
            cursorWidth: 4,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: Words.tabletName,
              labelStyle: anek(26, color: ink),
              floatingLabelStyle: anek(24, color: ink),
              enabledBorder: UnderlineInputBorder(borderSide: line),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: ink, width: 6)),
            ),
          ),
        ),
        for (var i = 0; i < 3; i++) _part(i),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
            child: HelpText(Line(_problem!), size: 26, weight: 650),
          ),
      ],
    );
  }

  Widget _part(int i) {
    final part = Words.dayParts[i], time = Words.clock(_times[i]);
    final grounds = Grounds.of(context);
    final ground = _on[i] ? grounds.other : grounds.main;
    final ink = grounds.main.ink;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: ink, width: 3))),
      child: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              flex: 3,
              child: Slab(
                ground: ground,
                lines: [Line(part)],
                selected: _on[i],
                onTap: () => _turn(i),
                builder: (context, g) => Padding(
                  padding: const EdgeInsets.fromLTRB(24, 10, 8, 10),
                  child: Row(children: [
                    SizedBox(width: 48, child: Text(_on[i] ? '1' : '0', style: anek(60, weight: 800, color: g.ink, height: 1.1))),
                    Expanded(child: _shrink(Text(part, style: anek(30, weight: 600, color: g.ink, height: 1.15)))),
                  ]),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Slab(
                ground: ground,
                lines: [const Line(Words.changeTime), Line(time)],
                onTap: () => _changeTime(i),
                builder: (context, g) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _shrink(Text(
                    time,
                    style: anek(26, weight: 600, color: g.ink)
                        .copyWith(decoration: TextDecoration.underline, decorationColor: g.ink, decorationThickness: 2),
                  )),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// With very large letters a word gets smaller instead of breaking in the middle.
  static Widget _shrink(Widget text) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: text);
}
