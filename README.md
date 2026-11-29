# VillaQuiz

An interactive Flutter story quiz about the history of Villasis, Pangasinan.
The Female Librarian guides players through 12 levels, with five four-choice
questions in each level.

## Story experience

The start screen and chat use the library background at
`assets/images/librar_bg.jpg`. The animated librarian portrait is
`assets/images/librarian_icon.png`. The story, transitions, questions, answer
choices, and feedback are structured in `assets/data/villasis_history.json`.
Level and question progress, correct answers, and unlocked levels are saved
locally. Players can replay unlocked levels from the home screen.

After selecting an answer, the player can change their choice until pressing
**CONTINUE** to submit it and reveal feedback. The next question waits for
**NEXT QUESTION**. Previous level messages are cleared when a new level begins,
and story narration is hidden when its quiz starts.

The temporary **Lives System** setting is enabled by default. From Level 2,
three submitted wrong answers restart the current level at Question 1 and reset
that level's score. The librarian explains the rule when Level 2 begins, and
hearts refill at the next level. Completing all 60 questions opens the final
score screen; **PLAY AGAIN** clears the current run and returns to the start
screen.

## Story narration

Story narration is controlled separately from sound effects in Settings. Its
volume slider defaults to 50% and applies to subsequent narration in addition
to the device's volume. Mark an introduction or story passage as
`{"text": "...", "speak": true}` in `assets/data/villasis_history.json` to read
it aloud; plain strings or passages without `speak: true` remain silent.
Questions and librarian feedback are also narrated; answer choices and player
answers are not. The play button repeats the current text, and Stop ends
playback. Narration uses the device's default voice.

`flutter_tts` supports Android, iOS, macOS, Windows, and web; Linux and devices
without a working voice retain the text and game controls. Browser autoplay
policies can require a user gesture.

## Sound effects

The sound-effects setting controls system sounds for answer feedback and app
controls. Sounds depend on the device and system settings, and Flutter does
not play system sounds on the web. System sounds use device volume, so the
app's saved sound-volume preference is not applied.

## Development

Run `flutter pub get`, `flutter analyze`, and `flutter test` from the project
root to validate the application.
