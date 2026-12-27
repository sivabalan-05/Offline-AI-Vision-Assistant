import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/sea.dart';
import '../design/signs.dart';
import '../speech.dart';
import '../words.dart';
import 'page_frame.dart';

/// "Not sure", "Not ready yet", "Camera is off": dim glass that says what to do.
class MessageScreen extends StatefulWidget {
  const MessageScreen({super.key, required this.title, required this.help, this.sign = Sign.stop, this.photo, this.again});

  final String title;
  final Line help;
  final Sign sign;

  /// The photo that was not clear. It is only in memory and gone when this screen closes.
  final Uint8List? photo;
  final void Function(BuildContext context)? again;

  @override
  State<MessageScreen> createState() => _MessageScreenState();
}

class _MessageScreenState extends State<MessageScreen> {
  @override
  void initState() {
    super.initState();
    final app = App.read(context);
    app.pulse.care();
    app.voice.say([Line(widget.title), widget.help]);
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    final card = CardFrame(
      sign: photo == null ? widget.sign : null,
      title: Line(widget.title),
      text: widget.help,
      foot: Foot(
        left: LongButton(Words.home, sign: Sign.home, onTap: () => Navigator.of(context).pop()),
        right: widget.again == null
            ? null
            : LongButton(Words.again, sign: Sign.again, kind: GlassKind.lit, onTap: () => widget.again!(context)),
      ),
    );
    return photo == null ? SeaScreen(child: card) : Scaffold(body: PhotoScreen(photo: TakenPhoto(photo), child: card));
  }
}

/// The photo that was just taken, filling the screen.
class TakenPhoto extends StatelessWidget {
  const TakenPhoto(this.bytes, {super.key});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) => Image.memory(bytes,
      fit: BoxFit.cover, cacheWidth: 1080, errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF1C3247)));
}
