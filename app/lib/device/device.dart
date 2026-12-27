import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// True on Windows. A computer cannot vibrate, and there the note moves while the camera stays still.
bool get onComputer => defaultTargetPlatform == TargetPlatform.windows;

/// True while TalkBack, VoiceOver, Narrator or NVDA reads the screen. Then the app does not read it a second time.
bool get readerOn => onComputer
    ? SemanticsBinding.instance.semanticsEnabled
    : WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.accessibleNavigation;
