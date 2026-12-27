import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/palette.dart';
import '../design/paving.dart';
import '../design/slab.dart';
import '../design/type.dart';
import '../speech.dart';
import '../tablets/dose.dart';
import '../words.dart';
import 'add_tablet_screen.dart';
import 'page_frame.dart';

/// The day as a path, from the first tablet to the last. Press one to mark it as taken.
class TabletsScreen extends StatelessWidget {
  const TabletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = App.of(context);
    return PageFrame(
      title: const Line(Words.tabletTimes),
      action: Words.addTablet,
      onAction: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AddTabletScreen())),
      children: [
        if (app.doses.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(horizontal: 24), child: HelpText(Line(Words.noTabletsHelp))),
        for (final dose in app.doses) _DoseRow(dose: dose, taken: app.taken.contains(dose.id)),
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
    final grounds = Grounds.of(context);
    final ground = taken ? grounds.other : grounds.main;
    final time = Words.clock(dose.minutes);
    final state = taken ? Words.taken : Words.notTaken;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 64, child: Paving(tread: Tread.bars, ground: ground)),
          Expanded(
            child: Slab(
              ground: ground,
              lines: [Line(time), Line.name(dose.name), Line(state)],
              onTap: () => App.read(context).toggleTaken(dose),
              builder: (context, g) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(time, style: anek(38, weight: 750, width: 88, color: g.ink, height: 1.1)),
                  Text(dose.name, style: anek(26, color: g.ink, height: 1.25)),
                  Text(state, style: anek(20, weight: 650, color: g.ink, height: 1.3)),
                ]),
              ),
            ),
          ),
          Slab(
            ground: ground,
            lines: [Line(Words.removeQuestion, dose.name), Line(time)],
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RemoveScreen(dose: dose))),
            builder: (context, g) => Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(Words.remove, style: anek(20, weight: 600, color: g.ink)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Asks before a reminder is removed, because a wrong touch could mean a missed tablet.
class RemoveScreen extends StatelessWidget {
  const RemoveScreen({super.key, required this.dose});

  final Dose dose;

  @override
  Widget build(BuildContext context) {
    final app = App.read(context);
    final time = Words.clock(dose.minutes);
    return PageFrame(
      title: Line(Words.removeQuestion, dose.name),
      action: Words.remove,
      onAction: () async {
        final navigator = Navigator.of(context);
        await app.removeDose(dose);
        unawaited(app.say(Words.removed));
        navigator.pop();
      },
      last: Words.keep,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: HelpText(Line(time), size: 38, weight: 600),
        ),
      ],
    );
  }
}
