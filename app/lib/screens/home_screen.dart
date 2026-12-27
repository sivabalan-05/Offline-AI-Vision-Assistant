import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/palette.dart';
import '../design/paving.dart';
import '../design/slab.dart';
import '../design/type.dart';
import '../device/device.dart';
import '../look/look_screen.dart';
import '../modes.dart';
import '../speech.dart';
import '../words.dart';
import 'message_screen.dart';
import 'settings_screen.dart';
import 'tablets_screen.dart';

/// Tells the home screen when the user comes back to it.
final routes = RouteObserver<ModalRoute<void>>();

/// Five words, always in the same place, so the thumb learns where they are.
/// The paving on the left shows which ones work: bars mean go, domes mean stop.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver, RouteAware {
  static const _smallestRow = 88.0;
  int? _under; // the word under a sliding finger

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routes.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void dispose() {
    routes.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The screen above was closed: say where the user is now.
  @override
  void didPopNext() {
    if (!readerOn) App.read(context).say(Words.home);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) App.read(context).refreshDay();
  }

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  void _open(Mode mode) => _push(mode.ready
      ? const LookScreen()
      : MessageScreen(title: Words.notReady, help: Line(Words.notReadyHelp, Words.mode(mode))));

  /// Without a screen reader, sliding a finger over the words says each one. Lifting it opens nothing.
  void _slide(double y, double rowHeight) {
    final row = (y / rowHeight).floor();
    if (row == _under || row < 0 || row >= Mode.values.length) return;
    _under = row;
    final app = App.read(context);
    app.pulse.edge();
    if (!readerOn) app.say(Words.mode(Mode.values[row]));
  }

  @override
  Widget build(BuildContext context) {
    final g = Grounds.of(context).main;
    return Scaffold(
      body: Column(children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(builder: (context, box) {
              final fits = box.maxHeight / Mode.values.length;
              final rowHeight = fits < _smallestRow ? _smallestRow : fits;
              return SingleChildScrollView(
                // When all five words fit, nothing scrolls: a sliding finger only listens.
                physics: fits < _smallestRow ? null : const NeverScrollableScrollPhysics(),
                child: Listener(
                  onPointerMove: (e) => _slide(e.localPosition.dy, rowHeight),
                  onPointerUp: (_) => _under = null,
                  onPointerCancel: (_) => _under = null,
                  child: Column(children: [
                    for (final mode in Mode.values)
                      SizedBox(height: rowHeight, child: _ModeRow(mode: mode, onTap: () => _open(mode))),
                  ]),
                ),
              );
            }),
          ),
        ),
        Container(height: 3, color: g.floor),
        _Bottom(onTablets: () => _push(const TabletsScreen()), onSettings: () => _push(const SettingsScreen())),
      ]),
    );
  }
}

class _ModeRow extends StatelessWidget {
  const _ModeRow({required this.mode, required this.onTap});

  final Mode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Slab(
        ground: Grounds.of(context).main,
        lines: [Line(Words.mode(mode))],
        hint: Line(mode.ready ? Words.hint(mode) : Words.notReady),
        onTap: onTap,
        builder: (context, g) => Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 64, child: mode.ready ? Paving(tread: Tread.bars, ground: g.signal) : Paving(tread: Tread.domes, ground: g)),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 16, top: 4, bottom: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: FillWord(Words.mode(mode), color: g.ink)),
                if (!mode.ready)
                  Text(Words.notReady,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: anek(18, weight: 550, color: g.ink, height: 1.2)),
              ]),
            ),
          ),
        ]),
      );
}

/// The next tablet, and the settings.
class _Bottom extends StatelessWidget {
  const _Bottom({required this.onTablets, required this.onSettings});

  final VoidCallback onTablets;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final g = Grounds.of(context).other;
    final next = App.of(context).next;
    final time = next == null ? Words.noTablets : Words.clock(next.minutes);
    return ColoredBox(
      color: g.floor,
      child: SafeArea(
        top: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Slab(
            ground: g,
            lines: [const Line(Words.tabletTimes), Line(time), if (next != null) Line.name(next.name)],
            onTap: onTablets,
            builder: (context, g) => Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(Words.tabletTimes, style: anek(30, weight: 700, color: g.ink, height: 1.15)),
                const SizedBox(height: 2),
                Text(next == null ? time : '$time  ${next.name}',
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: anek(24, color: g.ink, height: 1.25)),
              ]),
            ),
          ),
          Slab(
            ground: g,
            lines: const [Line(Words.settings)],
            onTap: onSettings,
            builder: (context, g) => Container(
              constraints: const BoxConstraints(minHeight: 60),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(Words.settings, style: anek(24, weight: 600, color: g.ink)),
            ),
          ),
        ]),
      ),
    );
  }
}
