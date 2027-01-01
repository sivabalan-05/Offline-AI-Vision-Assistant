import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../read/medicine/expiry.dart';
import '../read/medicine/medicine_reader.dart';
import '../speech.dart';
import '../words.dart';
import 'reading_screen.dart';

/// The name and the expiry date of a medicine. The glass is bright only when both are sure and the medicine is still good.
/// It always advises to ask someone, because the wrong medicine is dangerous.
class MedicineScreen extends StatelessWidget {
  const MedicineScreen({super.key, required this.answer, required this.today, this.photo, required this.again});

  final MedicineAnswer answer;
  final DateTime today;
  final Uint8List? photo;
  final void Function(BuildContext context) again;

  /// "Eldoper, Loperamide". A vitamin tablet can have ten ingredients: then its brand is enough.
  String? get _name {
    final medicine = answer.medicine;
    if (medicine == null) return null;
    final (brand, inside) = (medicine.brand, medicine.ingredients);
    return [if (brand.isNotEmpty) brand, if (brand.isEmpty || inside.length <= 3) ...inside].join(', ');
  }

  static String _month(Expiry date) => '${Words.months[date.month - 1]} ${date.year}';

  List<Line> get lines {
    final name = _name, expiry = answer.expiry;
    return [
      if (name == null)
        const Line(Words.noName)
      else
        answer.medicine!.sure ? Line.name(name) : Line(Words.maybe, name),
      if (expiry == null)
        const Line(Words.noExpiry)
      else
        Line(expiry.isOver(today) ? Words.expired : Words.expires, _month(expiry)),
      const Line(Words.askToBeSure),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final [name, expiry, ask] = lines;
    return ReadingScreen(
      lines: lines,
      sure: (answer.medicine?.sure ?? false) && answer.expiry != null && !answer.expiry!.isOver(today),
      words: [(name.text, 42), (expiry.text, 34), (ask.text, 24)],
      photo: photo,
      again: again,
    );
  }
}
