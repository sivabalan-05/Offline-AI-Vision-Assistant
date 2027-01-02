import 'modes.dart';

/// Every text the app shows. The screen is always in English.
///
/// Each text here is also a key in assets/speech/sentences.json, which says it in Tamil, Malayalam and
/// Hindi. So a new text needs a new line there too. {x} is filled with a word or a name.
abstract final class Words {
  // Home
  static String mode(Mode m) => switch (m) {
        Mode.currency => 'Money',
        Mode.bus => 'Bus',
        Mode.medicine => 'Medicine',
        Mode.text => 'Read',
        Mode.scene => 'Around me',
      };
  static String hint(Mode m) => switch (m) {
        Mode.currency => 'Tells you the value of a note',
        Mode.bus => 'Tells you the bus number and where it goes',
        Mode.medicine => 'Reads the name and the expiry date of a medicine',
        Mode.text => 'Reads signs and papers',
        Mode.scene => 'Tells you what is in front of you',
      };
  static const settings = 'Settings';
  static const home = 'Home';

  // Camera
  static const findNote = 'Show the note';
  static const left = 'Left';
  static const right = 'Right';
  static const up = 'Up';
  static const down = 'Down';
  static const holdStill = 'Hold still';
  static const tooDark = 'Too dark';
  static const reading = 'Reading';
  static const stillReading = 'Still reading';
  static const stop = 'Stop';
  static const lightOn = 'Light on';
  static const lightOff = 'Light off';
  static const takeNow = 'Take the photo now';
  static const noCamera = 'Camera is off';
  static const noCameraHelp = 'Open Settings and allow this app to use the camera.';

  // Answers
  static String rupees(int value) => '$value rupees';
  static const notSure = 'Not sure';
  static const notSureHelp = 'Open out one note, hold it in good light and try again.';
  static const noModel = 'Money reader is missing';
  static const noModelHelp = 'Install the app again to get it back.';
  static const again = 'Again';

  // Bus
  static const findBus = 'Show the front of the bus';
  static const busNumber = 'Bus number {x}';
  static const noNumber = 'Number not clear';
  static const onTheBoard = 'On the board: {x}';
  static const askToBeSure = 'Ask someone to be sure';
  static const busNotSureHelp = 'Point at the front of the bus and try again.';
  static const noBusModel = 'Bus reader is missing';

  // Medicine
  static const findStrip = 'Show the medicine';
  static const maybe = 'Maybe {x}';
  static const noName = 'Name not clear';
  static const expires = 'Expires in {x}';
  static const expired = 'Expired in {x}. Do not take it.';
  static const noExpiry = 'Expiry date not clear';
  static const medicineNotSureHelp = 'Lay the strip flat in good light and try again.';
  static const noMedicineModel = 'Medicine reader is missing';
  static const months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December', //
  ];

  // Read
  static const findText = 'Show the sign or paper';
  static const someNotClear = 'Some words are not clear';
  static const textNotSureHelp = 'Go closer, hold still and try again.';
  static const noTextModel = 'Text reader is missing';

  // Around me. The things themselves are in read/scene/things.dart.
  static const pointAhead = 'Point the camera ahead';
  static const thereMayBe = 'There may be';
  static const onlyGuess = 'This is a guess and can miss things. Check the way yourself.';
  static const sceneNotSureHelp = 'Hold it still, in good light, and try again.';
  static const gettingReady = 'Getting ready. This takes longer the first time.';
  static const noSceneModel = 'Scene reader is missing';

  // Walk. The names of the things are in walk/way_finder.dart.
  static const walk = 'Walk';
  static const walkHint = 'Warns you about things in your way';
  static const walkStart =
      'Hold the phone upright at your chest and walk slowly. I can miss steps, holes and thin things. Always use your cane too.';
  static const lookingAhead = 'Looking ahead';
  static const something = 'Something in the way';
  static const stopWalking = 'Stop walking';
  static String metres(int count) => count <= 1 ? '1 metre' : '$count metres';
  static const cannotSee = 'I cannot see the way';
  static const holdUpright = 'Hold the phone upright at your chest.';
  static const noWalkModel = 'Walk helper is missing';

  // Tablet times
  static const tabletTimes = 'Tablet times';
  static const noTablets = 'No times yet';
  static const noTabletsHelp = 'Add a tablet and you will be reminded when to take it.';
  static const addTablet = 'Add a tablet';
  static const tabletName = 'Name of the tablet';
  static const nameMissing = 'Write the name first';
  static const timeMissing = 'Choose at least one time';
  static const save = 'Save';
  static const saved = 'Saved';
  static const savedNoReminder = 'Saved, but reminders are off. Allow notifications in Settings.';
  static const taken = 'Taken';
  static const notTaken = 'Not taken';
  static const remove = 'Remove';
  static const removed = 'Removed';
  static const keep = 'Keep it';
  static const removeQuestion = 'Remove {x}?';
  static const timeFor = 'Time for {x}';
  static const changeTime = 'Change the time';

  /// Morning, noon and night, as in a "1-0-1" prescription.
  static const dayParts = ['Morning', 'Noon', 'Night'];

  /// 1200 minutes after midnight -> "8:00 pm".
  static String clock(int minutes) {
    final hour = minutes ~/ 60;
    return '${hour % 12 == 0 ? 12 : hour % 12}:${(minutes % 60).toString().padLeft(2, '0')} ${hour < 12 ? 'am' : 'pm'}';
  }

  // Settings and the first screen
  static const voice = 'Voice';
  static const chooseVoice = 'Choose the voice';
  static const chosen = 'I will speak this language';
  static const touchCorner = 'Touch this corner for this language';
  static const pressKey = 'Press this key for this language';
  static const speed = 'Speaking speed';
  static const slower = 'Slower';
  static const faster = 'Faster';
  static const speedSample = 'I will speak at this speed';
  static const screen = 'Screen';
  static const lightScreen = 'Light';
  static const darkScreen = 'Dark';

  /// The only text without a translation: it is needed when that voice is missing.
  static String noVoice(String language) =>
      'This device has no $language voice. Add it in the speech settings of the device.';
}
