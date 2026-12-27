import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/palette.dart';
import '../design/signs.dart';
import '../device/device.dart';
import '../speech.dart';
import '../words.dart';
import 'page_frame.dart';
import 'rows.dart';

/// Doctors here write tablets as "1-0-1": morning yes, noon no, night yes.
/// This screen has one switch for each of the three.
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
    final ink = Skin.of(context).ink;
    final savedAlready = _problem == Words.savedNoReminder;
    return PageFrame(
      title: const Line(Words.addTablet),
      action: savedAlready ? null : LongButton(Words.save, sign: Sign.check, kind: GlassKind.lit, onTap: _save),
      last: Words.tabletTimes,
      lastSign: Sign.left,
      children: [
        Glass(
          radius: 36,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
            child: TextField(
              controller: _name,
              style: letters(26, color: ink),
              cursorWidth: 4,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: Words.tabletName,
                labelStyle: letters(24, weight: FontWeight.w500, color: ink),
                floatingLabelStyle: letters(22, weight: FontWeight.w500, color: ink),
                enabledBorder: InputBorder.none,
                focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: ink, width: 4)),
              ),
            ),
          ),
        ),
        if (_problem != null) PlainText(_problem!, size: 24),
        const SizedBox(height: 14),
        GlassRows(rows: [for (var i = 0; i < 3; i++) _part(i)]),
      ],
    );
  }

  Widget _part(int i) {
    final part = Words.dayParts[i], time = Words.clock(_times[i]);
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        flex: 3,
        child: RowPart(
          lines: [Line(part)],
          selected: _on[i],
          onTap: () => _turn(i),
          child: Row(children: [
            _Switch(on: _on[i]),
            const SizedBox(width: 16),
            Expanded(child: Shrink(child: Text(part, style: letters(27, weight: FontWeight.w700)))),
          ]),
        ),
      ),
      Expanded(
        flex: 2,
        child: RowPart(
          lines: [const Line(Words.changeTime), Line(time)],
          onTap: () => _changeTime(i),
          child: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.fromLTRB(12, 0, 20, 0),
            child: Shrink(
              child: Text(time, style: letters(22).copyWith(decoration: TextDecoration.underline, decorationThickness: 2)),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _Switch extends StatelessWidget {
  const _Switch({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final skin = Skin.of(context);
    final time = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200);
    return AnimatedContainer(
      duration: time,
      width: 66,
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: on ? skin.ink : skin.ink.withValues(alpha: 0),
          border: Border.all(color: skin.ink, width: 3)),
      child: AnimatedAlign(
        duration: time,
        curve: Curves.easeOut,
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: SizedBox.square(
            dimension: 26,
            child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: on ? skin.paper : skin.ink))),
      ),
    );
  }
}
