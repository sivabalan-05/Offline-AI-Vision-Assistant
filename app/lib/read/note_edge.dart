/// The raised lines that RBI prints on the left and right edge of a note, so that blind people can tell
/// the notes apart by touch. The small notes have none.
int raisedLines(int value) => switch (value) { 100 || 200 => 4, 500 => 5, 2000 => 7, _ => 0 };
