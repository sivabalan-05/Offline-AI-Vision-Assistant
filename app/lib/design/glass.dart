import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'palette.dart';
import 'sea.dart';

/// One rule everywhere: bright glass means yes (ready, chosen, taken, sure). Dim glass means not yet.
enum GlassKind {
  dim,
  lit,

  /// The big lens on the home screen: a little clearer than [lit].
  sun;

  bool get bright => this != dim;

  Color tint({required bool dark}) => switch (this) {
        dim => dark ? const Color(0x61081421) : const Color(0x9EA6C6DA),
        lit => dark ? const Color(0xE6FFFFFF) : const Color(0xF2FFFFFF),
        sun => dark ? const Color(0xCCFFFFFF) : const Color(0xE0FFFFFF),
      };
  double get frost => switch (this) { dim => .82, lit => .70, sun => .60 };
  double get bend => switch (this) { dim => 36, lit => 40, sun => 48 };
}

/// A piece of glass with something written on it. Its letters and signs get the right colour by themselves.
class Glass extends StatelessWidget {
  const Glass({super.key, this.kind = GlassKind.dim, required this.radius, this.down = false, this.focused = false, required this.child});

  final GlassKind kind;
  final double radius;
  final bool down;
  final bool focused;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final skin = Skin.of(context), view = Behind.of(context);
    final ink = kind.bright ? deep : skin.ink;
    final corners = BorderRadius.circular(radius);
    final still = MediaQuery.disableAnimationsOf(context);
    final inside = DefaultTextStyle.merge(style: TextStyle(color: ink), child: child);
    return Container(
      // The keyboard focus on a computer: a clear line around the piece.
      foregroundDecoration: focused ? BoxDecoration(borderRadius: corners, border: Border.all(color: ink, width: 5)) : null,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: down ? 1 : 0),
        duration: still ? Duration.zero : const Duration(milliseconds: 120),
        child: inside,
        builder: (context, press, child) => view == null
            ? _OverPhoto(kind: kind, radius: radius, press: press, child: child!)
            : _OverSea(
                view: view,
                kind: kind,
                radius: radius,
                press: press,
                point: 1 / MediaQuery.devicePixelRatioOf(context),
                scroll: Scrollable.maybeOf(context)?.position,
                child: child,
              ),
      ),
    );
  }
}

/// Over the camera: one shared blur, a strong tint so that white words stay readable on a white wall, and a bright edge.
class _OverPhoto extends StatelessWidget {
  const _OverPhoto({required this.kind, required this.radius, required this.press, required this.child});

  final GlassKind kind;
  final double radius;
  final double press;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tint = kind.bright ? const Color(0xEBFFFFFF) : const Color(0xB8081421);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter.grouped(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: CustomPaint(painter: _Panel(Color.lerp(tint, const Color(0xFF7D8E9B), press * .4)!, radius), child: child),
      ),
    );
  }
}

class _Panel extends CustomPainter {
  const _Panel(this.colour, this.radius);

  final Color colour;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colour);
    paintRim(canvas, Offset.zero & size, radius);
  }

  @override
  bool shouldRepaint(_Panel old) => old.colour != colour || old.radius != radius;
}

/// The thin bright line where light from the top left meets the edge.
void paintRim(Canvas canvas, Rect box, double radius) => canvas.drawRRect(
      RRect.fromRectAndRadius(box.deflate(.75), Radius.circular(radius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xD9FFFFFF), Color(0x33FFFFFF), Color(0x33FFFFFF), Color(0x8CFFFFFF)],
          stops: [0, .35, .7, 1],
        ).createShader(box),
    );

/// Over the sea the picture behind is known, so the glass is worked out directly from it.
class _OverSea extends SingleChildRenderObjectWidget {
  const _OverSea({
    required this.view,
    required this.kind,
    required this.radius,
    required this.press,
    required this.point,
    required this.scroll,
    required super.child,
  });

  final SeaView view;
  final GlassKind kind;
  final double radius;
  final double press;
  final double point;
  final ScrollPosition? scroll;

  @override
  _RenderOverSea createRenderObject(BuildContext context) => _RenderOverSea(this);

  @override
  void updateRenderObject(BuildContext context, _RenderOverSea renderObject) => renderObject.look = this;
}

class _RenderOverSea extends RenderProxyBox {
  _RenderOverSea(this._look);

  _OverSea _look;
  ui.FragmentShader? _shader;

  set look(_OverSea value) {
    if (attached && value.scroll != _look.scroll) {
      _look.scroll?.removeListener(markNeedsPaint);
      value.scroll?.addListener(markNeedsPaint);
    }
    _look = value;
    markNeedsPaint();
  }

  // While a list scrolls, the glass moves over the sea and shows another part of it.
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _look.scroll?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _look.scroll?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  RenderSeaBox? get _sea {
    RenderObject? box = parent;
    while (box != null && box is! RenderSeaBox) {
      box = box.parent;
    }
    return box as RenderSeaBox?;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final sea = _sea;
    if (sea != null && !size.isEmpty) {
      final canvas = context.canvas
        ..save()
        ..translate(offset.dx, offset.dy);
      _glass(canvas, localToGlobal(Offset.zero, ancestor: sea), sea.size);
      canvas.restore();
    }
    super.paint(context, offset);
  }

  void _glass(Canvas canvas, Offset at, Size screen) {
    final view = _look.view, kind = _look.kind, box = Offset.zero & size;
    final radius = _look.radius.clamp(0.0, size.shortestSide / 2);
    final shape = RRect.fromRectAndRadius(box, Radius.circular(radius));
    canvas.drawRRect(
        shape.shift(const Offset(0, 7)).deflate(2),
        Paint()
          ..color = Color(view.dark ? 0x59000000 : 0x2E0A1B2A)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11));

    final tint = kind.tint(dark: view.dark), sharp = view.sharp, soft = view.soft, program = Sea.program;
    if (sharp == null || soft == null || program == null) {
      canvas
        ..save()
        ..clipRRect(shape)
        ..translate(-at.dx, -at.dy);
      view.paint(canvas, at & size, screen, blurred: true);
      canvas
        ..restore()
        ..drawRRect(shape, Paint()..color = tint);
      paintRim(canvas, box, radius);
      if (_look.press > 0) {
        canvas.drawRRect(shape, Paint()..color = (view.dark ? white : deep).withValues(alpha: .14 * _look.press));
      }
      return;
    }

    final fit = SeaView.fit(sharp, screen), shader = _shader ??= program.fragmentShader();
    final numbers = [
      at.dx, at.dy, size.width, size.height, screen.width, screen.height, fit.width, fit.height, view.zoom, //
      radius, kind.frost, kind.bend, view.veil ? 1.0 : 0.0, view.dark ? 1.0 : 0.0, _look.press, _look.point,
      tint.r, tint.g, tint.b, tint.a,
    ];
    for (final (i, number) in numbers.indexed) {
      shader.setFloat(i, number);
    }
    shader
      ..setImageSampler(0, sharp)
      ..setImageSampler(1, soft);
    canvas.drawRect(box, Paint()..shader = shader);
  }
}
