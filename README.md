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
**CONTINUE** to submit it and reveal feedback. The choices then disappear,
while the submitted answer remains in the chat. The next question waits for
**NEXT QUESTION**. Previous level messages are cleared when a new level
begins, and story narration is hidden when its quiz starts.

The temporary **Lives System** setting is enabled by default. From Level 2,
three submitted wrong answers restart the current level at Question 1 and reset
that level's score. The librarian explains the rule when Level 2 begins, and
hearts refill at the next level. Completing all 60 questions opens the final
score screen; **PLAY AGAIN** clears the current run and returns to the start
screen.

Casual mode has 21 barangay-named levels of 10 questions. Levels 1–10 use the
general question bank, levels 11–16 use story questions, and levels 17–21 reuse
the first five story question sets.
Survival begins only after the player confirms they are ready and the countdown
finishes. Players start with five lives and regain one life after every five
consecutive correct answers, up to five lives. A wrong answer or timeout
resets the streak.

Each completed story level shows its score, accuracy, and Knowledge Points
(KP) before continuing. Casual and survival results also show accuracy and KP.
KP is awarded per attempt, not accumulated: each correct answer is worth
10 KP. A perfect story level earns a 1.5x multiplier, capped at 100 KP per
level. In survival, each successive block of 10 correct answers increases the
multiplier by 1.5x: answers 1–10 earn 10 KP each, 11–20 earn 15 KP each, and
21–30 earn 22.5 KP each. Survival accuracy counts questions actually played,
including timed-out questions.

Phone and on-screen Back ask for confirmation during quizzes. Story saves its
current question checkpoint (except level replays); a submitted answer on that
question must be answered again after resuming. Casual and survival discard an
unfinished attempt. The survival timer pauses during confirmation. Back leaves
story narration immediately, and exiting from the home screen asks first.

## Story mode

Story introductions, chapter passages, questions, and feedback are displayed as
text in the librarian chat. Players advance through passages and answer
questions using the on-screen controls. Voiceovers cover the entire story:
introductions, level narration, transitions, questions, answer feedback, and the
completion passages.
Pressing the next control during a passage or answer feedback stops that clip
and advances immediately.

## Sound effects

The sound-effects setting controls system sounds for answer feedback and app
controls. Sounds depend on the device and system settings, and Flutter does
not play system sounds on the web. System sounds use device volume, so the
app's saved sound-volume preference is not applied.

## Development

Run `flutter pub get`, `flutter analyze`, and `flutter test` from the project
root to validate the application.
