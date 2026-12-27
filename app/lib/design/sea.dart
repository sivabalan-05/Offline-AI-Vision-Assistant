import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// The pictures of the sea and the glass program. Loaded once, before the first screen.
abstract final class Sea {
  static final _pictures = <String, ui.Image>{};
  static ui.FragmentProgram? program;

  /// If something is missing the app still works: plain colours instead of the sea, frosted panels instead of bent glass.
  static Future<void> load() async {
    try {
      for (final name in const ['day', 'dusk', 'day-wide', 'dusk-wide']) {
        for (final file in [name, '$name-soft']) {
          final data = await rootBundle.load('assets/sea/$file.jpg');
          final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
          _pictures[file] = (await codec.getNextFrame()).image;
        }
      }
      program = await ui.FragmentProgram.fromAsset('shaders/glass.frag');
    } catch (e) {
      debugPrint('No glass on this device: $e');
    }
  }
}

/// What lies behind the glass on one screen: the picture, how it fills the screen, and whether it is veiled.
@immutable
class SeaView {
  const SeaView({required this.dark, required this.wide, required this.veil});

  final bool dark;
  final bool wide;

  /// Lists get a soft, calm background.
  final bool veil;

  String get _name => '${dark ? 'dusk' : 'day'}${wide ? '-wide' : ''}';
  ui.Image? get sharp => Sea._pictures[_name];
  ui.Image? get soft => Sea._pictures['$_name-soft'];
  double get zoom => veil ? 1.14 : 1.02;
  Color get plain => dark ? const Color(0xFF1C3247) : const Color(0xFFB9D0DE);
  Color get _wash => dark ? const Color(0x80000000) : const Color(0x73E6F0F6);

  /// The part of the picture that fills a screen without stretching it, as width and height from 0 to 1.
  static Size fit(ui.Image image, Size screen) {
    final a = screen.width / screen.height, b = image.width / image.height;
    return a > b ? Size(1, b / a) : Size(a / b, 1);
  }

  /// Draws the piece [part] of the screen.
  void paint(Canvas canvas, Rect part, Size screen, {required bool blurred}) {
    final image = blurred || veil ? soft : sharp;
    if (image == null) {
      canvas.drawRect(part, Paint()..color = plain);
    } else {
      final f = fit(image, screen);
      double x(double v) => ((v / screen.width - .5) * f.width / zoom + .5) * image.width;
      double y(double v) => ((v / screen.height - .5) * f.height / zoom + .5) * image.height;
      canvas.drawImageRect(image, Rect.fromLTRB(x(part.left), y(part.top), x(part.right), y(part.bottom)), part,
          Paint()..filterQuality = FilterQuality.medium);
    }
    if (veil) canvas.drawRect(part, Paint()..color = _wash);
  }

  @override
  bool operator ==(Object other) => other is SeaView && other.dark == dark && other.wide == wide && other.veil == veil;

  @override
  int get hashCode => Object.hash(dark, wide, veil);
}

/// Tells the glass what is behind it. [view] is null over a photo or the camera.
class Behind extends InheritedWidget {
  const Behind({super.key, required this.view, required super.child});

  final SeaView? view;

  static SeaView? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Behind>()?.view;

  @override
  bool updateShouldNotify(Behind oldWidget) => view != oldWidget.view;
}

/// A screen over the sea.
class SeaScreen extends StatelessWidget {
  const SeaScreen({super.key, this.veil = false, required this.child});

  final bool veil;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final view = SeaView(dark: Skin.of(context).dark, wide: size.width > size.height, veil: veil);
    return SeaBox(
      view: view,
      child: Behind(view: view, child: Scaffold(backgroundColor: Colors.transparent, body: SizedBox.expand(child: child))),
    );
  }
}

/// Paints the sea. The glass above looks up this box to know where on the sea it lies.
class SeaBox extends SingleChildRenderObjectWidget {
  const SeaBox({super.key, required this.view, required super.child});

  final SeaView view;

  @override
  RenderSeaBox createRenderObject(BuildContext context) => RenderSeaBox(view);

  @override
  void updateRenderObject(BuildContext context, RenderSeaBox renderObject) => renderObject.view = view;
}

class RenderSeaBox extends RenderProxyBox {
  RenderSeaBox(this._view);

  SeaView _view;
  set view(SeaView value) {
    if (value == _view) return;
    _view = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.canvas.save();
    context.canvas.translate(offset.dx, offset.dy);
    _view.paint(context.canvas, Offset.zero & size, size, blurred: false);
    context.canvas.restore();
    super.paint(context, offset);
  }
}

/// A screen over the camera, or over the photo that was just taken. The glass on it is always the dark one.
class PhotoScreen extends StatelessWidget {
  const PhotoScreen({super.key, required this.photo, required this.child});

  final Widget photo;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Skin(
          dark: true,
          child: Behind(
            view: null,
            // All pieces of glass share one blurred copy of the picture, which is much less work for the phone.
            child: BackdropGroup(child: Stack(fit: StackFit.expand, children: [ExcludeSemantics(child: photo), child])),
          ),
        ),
      );
}
