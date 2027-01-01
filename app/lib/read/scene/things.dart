/// The only things that "Around me" may say, each with the words our model uses for it.
///
/// The model writes free English sentences. It makes up brand names and words on signs, and it mixes up left and right. So the app
/// never says such a sentence: it only looks for these things in it. Each one is in assets/speech/sentences.json too, which
/// makes the answer the same in all languages of the voice.
const things = <String, String>{
  'People': 'person people man men woman women boy boys girl girls crowd pedestrian pedestrians someone',
  'Child': 'child children kid kids baby',
  'Dog': 'dog dogs puppy',
  'Cat': 'cat cats kitten',
  'Cow': 'cow cows bull bulls ox cattle buffalo',
  'Goat': 'goat goats sheep',
  'Bird': 'bird birds crow pigeon pigeons hen chickens',
  'Car': 'car cars taxi van suv jeep',
  'Bus': 'bus buses',
  'Truck': 'truck trucks lorry lorries tractor',
  'Auto': 'auto autos rickshaw rickshaws tuk',
  'Two-wheeler': 'motorcycle motorcycles motorbike motorbikes scooter scooters moped bike bikes',
  'Bicycle': 'bicycle bicycles cyclist',
  'Train': 'train trains',
  'Boat': 'boat boats ship',
  'Machine': 'machine machines crane excavator',
  'Road': 'road roads street streets highway',
  'Footpath': 'footpath sidewalk walkway pavement path pathway',
  'Stairs': 'stairs staircase stairway steps escalator',
  'Door': 'door doors doorway',
  'Gate': 'gate gates',
  'Wall': 'wall walls',
  'Fence': 'fence railing railings',
  'Window': 'window windows',
  'Building': 'building buildings tower',
  'House': 'house houses home hut',
  'Temple': 'temple church mosque',
  'Shop': 'shop shops store stores stall stalls market supermarket',
  'Room': 'room bedroom classroom hallway corridor office',
  'Kitchen': 'kitchen',
  'Tree': 'tree trees palm',
  'Plant': 'plant plants bush bushes flower flowers',
  'Grass': 'grass grassy lawn',
  'Water': 'water puddle river lake pond sea ocean',
  'Pole': 'pole poles post lamppost pillar pillars',
  'Signboard': 'sign signs signboard billboard',
  'Stones': 'stone stones rock rocks rubble bricks',
  'Garbage': 'garbage trash rubbish litter',
  'Fire': 'fire flame flames',
  'Gas cylinder': 'propane cylinder',
  'Bench': 'bench benches',
  'Chair': 'chair chairs stool seat seats',
  'Table': 'table tables desk desks counter countertop',
  'Bed': 'bed beds',
  'Sofa': 'sofa couch',
  'Cupboard': 'cupboard cabinet cabinets shelf shelves wardrobe',
  'Fridge': 'fridge refrigerator freezer',
  'Stove': 'stove oven grill',
  'Sink': 'sink',
  'Toilet': 'toilet bathroom',
  'Fan': 'fan fans',
  'Lamp': 'lamp lamps bulb',
  'Television': 'television televisions tv',
  'Computer': 'computer computers laptop laptops monitor monitors keyboard',
  'Phone': 'phone phones smartphone telephone',
  'Remote control': 'remote',
  'Clock': 'clock',
  'Book': 'book books notebook dictionary dictionaries magazine',
  'Paper': 'paper papers menu newspaper envelope card',
  'Box': 'box boxes carton package',
  'Bag': 'bag bags backpack suitcase',
  'Bottle': 'bottle bottles',
  'Tin': 'can cans tin tins jar',
  'Cup': 'cup cups mug mugs',
  'Glass': 'glass',
  'Plate': 'plate plates dish dishes bowl bowls tray',
  'Pot': 'pot pots pan pans',
  'Knife': 'knife knives scissors',
  'Food': 'food bread rice chicken cookies pizza soup fruit fruits vegetables',
  'Clothes': 'shirt shirts clothes clothing jeans pants dress jacket sweater sock socks',
  'Cloth': 'cloth towel towels blanket curtain curtains fabric',
  'Shoes': 'shoe shoes sandals slippers',
  'Mirror': 'mirror',
};

const mostThings = 6; // more at once cannot be remembered

/// From here on the sentence tells what is printed on a thing: "a book with a picture of a dog" is no dog.
final _printed = RegExp(r'\b((pictures?|photos?|images?|drawings?|prints?) of|logo|words?|says|reads|name|named|called|labell?ed|cover)\b');

/// The model itself says that it cannot see well.
final _unclear = RegExp(r'\bnot (sure|clear|clearly|fully)\b');

final _thingOf = {for (final MapEntry(:key, :value) in things.entries) for (final word in value.split(' ')) word: key};

/// The things in a sentence of the model, in its order. Empty when the app knows none of them.
List<String> thingsIn(String sentence) {
  final text = sentence.toLowerCase();
  if (_unclear.hasMatch(text)) return [];
  final real = text.split(_printed).first.replaceAll(RegExp(r'\bcan (be|see|not)\b'), ''); // here "can" is no tin
  final found = <String>{};
  // "cow's hide" is no cow, so a word with 's does not count.
  for (final word in RegExp(r"[a-z]+(?:['\u2019][a-z]+)?").allMatches(real)) {
    final thing = _thingOf[word[0]];
    if (thing != null) found.add(thing);
  }
  return found.take(mostThings).toList();
}
