# quizapp

A new Flutter project.

## Story chapters

The chapter buttons below Start History open a chapter separately without
changing the saved story position. Chapter 1 is available initially; completing
each chapter unlocks the next one. Unlocks persist after finishing the story
and are cleared by Reset History Progress in Settings.

## Story narration

Story narration is controlled separately from sound effects in Settings. Its
volume slider defaults to 50% and applies to subsequent narration in addition
to the device's volume. Mark
an introduction or chapter passage as `{"text": "...", "speak": true}` in
`assets/data/villasis_history.json` to read it aloud; plain strings or passages
without `speak: true` remain silent. Story-mode quiz questions and feedback
are also narrated; choices and the player's answers are not. The play button
repeats the current text, and Stop ends playback. Feedback continues to the
next question after speech finishes or is stopped.

Speech uses the device's default voice. `flutter_tts` supports Android, iOS,
macOS, Windows and web; Linux and devices without a working voice retain the
text and game controls. Browser autoplay policies can require a user gesture.
Pronunciation varies by voice: have a local speaker check Pandoyocan, oyocan,
and mocmoc on target devices before relying on a particular voice or phonetic
substitution.

## Sound effects

The sound-effects setting enables a generic system click on Android and iOS,
or a system alert on Windows, macOS and Linux, for the existing correct-answer,
incorrect-answer, timeout and chapter-completion hooks, and for app controls.
Quiz choices use the answer-feedback sound rather than an extra tap sound.
The same sound is used for each event. Sounds depend on the device and system settings, and Flutter
does not play system sounds on the web. System sounds use device volume, so
the app's saved sound-volume preference is not applied. The sound-effects
switch controls quiz effects; other platform UI sounds may still be audible.

There are no bundled sound effects yet. For distinct, consistent audio, add
appropriately licensed assets for correct answers, incorrect answers/timeouts,
chapter completion, button taps and game over, plus an audio player capable of
per-effect volume control. A separate game-over event still needs a call site.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
