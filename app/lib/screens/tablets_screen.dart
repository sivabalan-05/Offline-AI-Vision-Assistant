import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/palette.dart';
import '../design/pressable.dart';
import '../design/sea.dart';
import '../design/signs.dart';
import '../speech.dart';
import '../tablets/dose.dart';
import '../words.dart';
import 'add_tablet_screen.dart';
import 'page_frame.dart';
import 'rows.dart';

/// The tablets of the day, from the first to the last. Press one to mark it as taken.
class TabletsScreen extends StatelessWidget {
  const TabletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = App.of(context);
    return PageFrame(
      title: const Line(Words.tabletTimes),
      action: LongButton(
        Words.addTablet,
        sign: Sign.add,
        kind: GlassKind.lit,
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AddTabletScreen())),
      ),
      children: [
        if (app.doses.isEmpty)
          Glass(
            radius: 36,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Spoken(const [Line(Words.noTabletsHelp)],
                  child: Text(Words.noTabletsHelp, style: letters(26, weight: FontWeight.w500, height: 1.35))),
            ),
          )
        else
          GlassRows(rows: [for (final dose in app.doses) _DoseRow(dose: dose, taken: app.taken.contains(dose.id))]),
      ],
    );
  }
}

class _DoseRow extends StatelessWidget {
  const _DoseRow({required this.dose, required this.taken});

  final Dose dose;
  final bool taken;

  @override
  Widget build(BuildContext context) {
    final time = Words.clock(dose.minutes);
    final state = taken ? Words.taken : Words.notTaken;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: RowPart(
          lines: [Line(time), Line.name(dose.name), Line(state)],
          onTap: () => App.read(context).toggleTaken(dose),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              _Tick(on: taken),
              const SizedBox(width: 16),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Shrink(child: Text(time, style: letters(27, weight: FontWeight.w700))),
                  Text(dose.name, style: letters(20, weight: FontWeight.w500, height: 1.3)),
                  Text(state, style: letters(18, height: 1.3)),
                ]),
              ),
            ]),
          ),
        ),
      ),
      RowPart(
        lines: [Line(Words.removeQuestion, dose.name), Line(time)],
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RemoveScreen(dose: dose))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 20, 0),
          child: SizedBox(width: 74, child: Shrink(alignment: Alignment.centerRight, child: Text(Words.remove, style: letters(19)))),
        ),
      ),
    ]);
  }
}

/// An empty ring, or a filled one with a tick.
class _Tick extends StatelessWidget {
  const _Tick({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final skin = Skin.of(context);
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration:
          BoxDecoration(shape: BoxShape.circle, color: on ? skin.ink : null, border: Border.all(color: skin.ink, width: 3)),
      child: on ? SignIcon(Sign.check, color: skin.paper) : null,
    );
  }
}

/// Asks before a reminder is removed, because a wrong touch could mean a missed tablet.
class RemoveScreen extends StatelessWidget {
  const RemoveScreen({super.key, required this.dose});

  final Dose dose;

  Future<void> _remove(BuildContext context) async {
    final app = App.read(context), navigator = Navigator.of(context);
    await app.removeDose(dose);
    unawaited(app.say(Words.removed));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final title = Line(Words.removeQuestion, dose.name);
    return SayOnOpen(
      title,
      child: SeaScreen(
        child: CardFrame(
          sign: Sign.medicine,
          title: title,
          text: Line(Words.clock(dose.minutes)),
          foot: Foot(
            left: LongButton(Words.keep, sign: Sign.left, onTap: () => Navigator.of(context).pop()),
            right: LongButton(Words.remove, sign: Sign.stop, kind: GlassKind.lit, onTap: () => _remove(context)),
          ),
        ),
      ),
    );
  }
}
