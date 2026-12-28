import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/palette.dart';
import '../design/sea.dart';
import '../design/signs.dart';
import '../device/device.dart';
import '../look/look_screen.dart';
import '../modes.dart';
import '../speech.dart';
import '../words.dart';
import 'message_screen.dart';
import 'page_frame.dart';
import 'settings_screen.dart';
import 'tablets_screen.dart';

/// Tells the home screen when the user comes back to it.
final routes = RouteObserver<ModalRoute<void>>();

Sign signOf(Mode mode) => switch (mode) {
      Mode.currency => Sign.camera,
      Mode.bus => Sign.bus,
      Mode.medicine => Sign.medicine,
      Mode.text => Sign.read,
      Mode.scene => Sign.around,
    };

/// Money is one large lens at the top, the other four are tiles below it. They never move, so the thumb
/// learns where they are. Bright glass works now, dim glass is not ready yet.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver, RouteAware {
  static const _smallestTile = 88.0;
  static const _gap = 12.0;
  final _places = {for (final mode in Mode.values) mode: GlobalKey()};
  Mode? _under; // the word under a sliding finger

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
      ? LookScreen(mode: mode)
      : MessageScreen(title: Words.notReady, help: Line(Words.notReadyHelp, Words.mode(mode)), sign: signOf(mode)));

  /// Without a screen reader, sliding a finger over the glass says each word. Lifting it opens nothing.
  void _slide(Offset finger) {
    for (final MapEntry(key: mode, value: place) in _places.entries) {
      final box = place.currentContext?.findRenderObject() as RenderBox?;
      if (mode == _under || box == null || !box.size.contains(box.globalToLocal(finger))) continue;
      _under = mode;
      final app = App.read(context);
      app.pulse.edge();
      if (!readerOn) app.say(Words.mode(mode));
      return;
    }
  }

  @override
  Widget build(BuildContext context) => SeaScreen(
        child: Column(children: [
          Expanded(
            child: SafeArea(
              bottom: false,
              child: Listener(
                onPointerMove: (e) => _slide(e.position),
                onPointerUp: (_) => _under = null,
                onPointerCancel: (_) => _under = null,
                child: LayoutBuilder(builder: (context, box) => isWide(box) ? _wide(box) : _tall(box)),
              ),
            ),
          ),
          _Bottom(onTablets: () => _push(const TabletsScreen()), onSettings: () => _push(const SettingsScreen())),
        ]),
      );

  Widget _tall(BoxConstraints box) {
    final lens = (box.maxWidth * .74).clamp(0.0, box.maxHeight * .42);
    final left = box.maxHeight - lens - 34;
    final fits = left >= 2 * _smallestTile + _gap;
    return SingleChildScrollView(
      // When everything fits, nothing scrolls: a sliding finger only listens.
      physics: fits ? const NeverScrollableScrollPhysics() : null,
      child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(0, 14, 0, 20), child: _money(lens)),
        SizedBox(height: fits ? left : 2 * _smallestTile + _gap, child: _tiles(const EdgeInsets.symmetric(horizontal: 16))),
      ]),
    );
  }

  Widget _wide(BoxConstraints box) => Row(children: [
        Expanded(child: Center(child: _money((box.maxWidth * .36).clamp(0.0, box.maxHeight * .86)))),
        Expanded(child: _tiles(const EdgeInsets.fromLTRB(0, 20, 28, 4))),
      ]);

  Widget _money(double size) => SizedBox.square(
        key: _places[Mode.currency],
        dimension: size,
        child: GlassButton(
          kind: GlassKind.sun,
          radius: size / 2,
          lines: [Line(Words.mode(Mode.currency))],
          hint: Line(Words.hint(Mode.currency)),
          onTap: () => _open(Mode.currency),
          child: Center(
            // As large as the lens allows, so the phone's text size must not grow them again.
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('₹', textScaler: TextScaler.noScaling, style: letters(size * .40, height: 1)),
              Text(Words.mode(Mode.currency),
                  textScaler: TextScaler.noScaling, style: letters(size * .16, weight: FontWeight.w700, height: 1.2)),
            ]),
          ),
        ),
      );

  Widget _tiles(EdgeInsets around) {
    Widget tile(Mode mode) => Expanded(child: _Tile(key: _places[mode], mode: mode, onTap: () => _open(mode)));
    Widget row(Mode left, Mode right) => Expanded(
          child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [tile(left), const SizedBox(width: _gap), tile(right)]),
        );
    return Padding(
      padding: around,
      child: Column(children: [row(Mode.bus, Mode.medicine), const SizedBox(height: _gap), row(Mode.text, Mode.scene)]),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.mode, required this.onTap});

  final Mode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GlassButton(
        kind: mode.ready ? GlassKind.lit : GlassKind.dim,
        radius: 36,
        lines: [Line(Words.mode(mode))],
        hint: Line(mode.ready ? Words.hint(mode) : Words.notReady),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(flex: 2, child: Shrink(alignment: Alignment.topLeft, child: SignIcon(signOf(mode), size: 38))),
              Flexible(
                flex: 3,
                child: Shrink(
                  alignment: Alignment.bottomLeft,
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(Words.mode(mode), style: letters(26, weight: FontWeight.w700)),
                    if (!mode.ready) Text(Words.notReady, style: letters(17, weight: FontWeight.w500, height: 1.3)),
                  ]),
                ),
              ),
            ],
          ),
        ),
      );
}

/// The next tablet, and the settings.
class _Bottom extends StatelessWidget {
  const _Bottom({required this.onTablets, required this.onSettings});

  final VoidCallback onTablets;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final next = App.of(context).next;
    final time = next == null ? Words.noTablets : Words.clock(next.minutes);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
        child: Row(children: [
          Expanded(
            child: GlassButton(
              radius: 38,
              lines: [const Line(Words.tabletTimes), Line(time), if (next != null) Line.name(next.name)],
              onTap: onTablets,
              child: Container(
                constraints: const BoxConstraints(minHeight: 76),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                child: Row(children: [
                  const SignIcon(Sign.alarm, size: 32),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Shrink(child: Text(Words.tabletTimes, style: letters(22, weight: FontWeight.w700))),
                      Text(next == null ? time : '$time  ${next.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: letters(18, weight: FontWeight.w500, height: 1.3)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(width: _HomeScreenState._gap),
          GlassButton(
            radius: 38,
            lines: const [Line(Words.settings)],
            onTap: onSettings,
            child: const SizedBox.square(dimension: 76, child: Center(child: SignIcon(Sign.settings, size: 40))),
          ),
        ]),
      ),
    );
  }
}
