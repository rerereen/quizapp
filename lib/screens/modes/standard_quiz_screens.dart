import 'dart:async';
import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/general_question_model.dart';
import '../../models/history_quiz_models.dart';
import '../../services/general_question_data_service.dart';
import '../../services/sound_service.dart';
import '../../services/stats_service.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/common/common.dart';

class SurvivalModeScreen extends StatelessWidget {
  const SurvivalModeScreen({super.key});

  static const String routeName = '/survival';

  @override
  Widget build(BuildContext context) =>
      const _StandardQuizScreen(survival: true);
}

class CasualModeScreen extends StatelessWidget {
  const CasualModeScreen({super.key});

  static const String routeName = '/casual';

  @override
  Widget build(BuildContext context) => const _CasualLevelSelect();
}

class _CasualLevelSelect extends StatelessWidget {
  const _CasualLevelSelect();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(title: 'Casual Mode'),
      body: SafeArea(
        child: GridView.builder(
          padding: const EdgeInsets.all(20),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.05,
          ),
          itemCount: 5,
          itemBuilder: (BuildContext context, int index) => LevelCard(
            icon: Icons.menu_book_rounded,
            title: 'LEVEL ${index + 1}',
            questionCount: 10,
            stars: 0,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _StandardQuizScreen(casualLevel: index + 1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StandardQuizScreen extends StatefulWidget {
  const _StandardQuizScreen({this.survival = false, this.casualLevel});

  final bool survival;
  final int? casualLevel;

  @override
  State<_StandardQuizScreen> createState() => _StandardQuizScreenState();
}

class _StandardQuizScreenState extends State<_StandardQuizScreen> {
  static const int _questionSeconds = 15;

  final Random _random = Random();
  List<GeneralQuestion> _questions = <GeneralQuestion>[];
  int _index = 0;
  int _score = 0;
  int _correctCount = 0;
  int _lives = 3;
  int _streak = 0;
  int _bestStreak = 0;
  int _secondsLeft = _questionSeconds;
  Timer? _questionTimer;
  bool _loading = true;
  bool _answered = false;
  bool _revealed = false;
  QuestionChoice? _selectedChoice;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  @override
  void dispose() {
    _questionTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    final List<GeneralQuestion> pool = await const GeneralQuestionDataService()
        .load();
    if (widget.survival) {
      const int targetCount = 30;
      final List<GeneralQuestion> selected = <GeneralQuestion>[];
      for (final String difficulty in <String>['easy', 'medium', 'hard']) {
        final List<GeneralQuestion> tier =
            pool
                .where(
                  (GeneralQuestion question) =>
                      question.difficulty == difficulty,
                )
                .toList()
              ..shuffle(_random);
        selected.addAll(tier.take(10));
      }
      // Backfill from the rest of the pool when a difficulty tier is missing
      // or underpopulated in the data, so survival still uses the full bank.
      if (selected.length < targetCount) {
        final Set<String> usedIds = selected
            .map((GeneralQuestion q) => q.id)
            .toSet();
        final List<GeneralQuestion> remaining =
            pool
                .where(
                  (GeneralQuestion question) => !usedIds.contains(question.id),
                )
                .toList()
              ..shuffle(_random);
        selected.addAll(remaining.take(targetCount - selected.length));
      }
      _questions = selected..shuffle(_random);
    } else {
      final int start = (widget.casualLevel! - 1) * 10;
      _questions = pool.skip(start).take(10).toList(growable: false);
    }
    if (mounted) setState(() => _loading = false);
    if (!mounted) return;
    if (widget.survival) await _showSurvivalCountdown();
    if (mounted) _startQuestionTimer();
  }

  Future<void> _showSurvivalCountdown() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SurvivalCountdownDialog(
        onComplete: () {
          if (mounted) Navigator.of(context, rootNavigator: true).pop();
        },
      ),
    );
  }

  // Survival mode only: auto-fail the question when time runs out.
  void _startQuestionTimer() {
    _questionTimer?.cancel();
    if (!widget.survival) return;
    setState(() => _secondsLeft = _questionSeconds);
    _questionTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
        _handleTimeout();
        return;
      }
      setState(() => _secondsLeft--);
    });
  }

  void _handleTimeout() {
    if (_answered) return;
    HapticFeedback.heavyImpact();
    unawaited(SoundService.instance.play(SoundEffect.incorrectAnswer));
    setState(() {
      _answered = true;
      _revealed = true;
      _streak = 0;
      _lives--;
    });
  }

  void _answer(QuestionChoice choice) {
    if (_answered) return;
    _questionTimer?.cancel();
    HapticFeedback.lightImpact();
    setState(() {
      _answered = true;
      _selectedChoice = choice;
    });
    Future<void>.delayed(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      final bool correct = choice.id == _questions[_index].correctChoiceId;
      correct ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
      unawaited(
        SoundService.instance.play(
          correct ? SoundEffect.correctAnswer : SoundEffect.incorrectAnswer,
        ),
      );
      setState(() {
        _revealed = true;
        if (correct) {
          _correctCount++;
          _streak++;
          if (_streak > _bestStreak) _bestStreak = _streak;
          _score += 1 + (_streak ~/ 5);
        } else {
          _streak = 0;
          if (widget.survival) _lives--;
        }
      });
    });
  }

  void _next() {
    if (_lives == 0 || _index == _questions.length - 1) {
      unawaited(
        StatsService.instance.recordStandardQuiz(
          survival: widget.survival,
          correct: _correctCount,
          total: _questions.length,
          bestStreak: _bestStreak,
        ),
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => _ModeResultScreen(
            survival: widget.survival,
            score: _score,
            total: _questions.length,
            casualLevel: widget.casualLevel,
          ),
        ),
      );
      return;
    }
    setState(() {
      _index++;
      _answered = false;
      _revealed = false;
      _selectedChoice = null;
    });
    _startQuestionTimer();
  }

  AnswerOptionState _stateFor(QuestionChoice choice) {
    final bool isCorrectChoice =
        choice.id == _questions[_index].correctChoiceId;
    if (!_revealed) {
      return _selectedChoice?.id == choice.id
          ? AnswerOptionState.selected
          : AnswerOptionState.defaultState;
    }
    if (isCorrectChoice) return AnswerOptionState.correct;
    if (_selectedChoice?.id == choice.id) return AnswerOptionState.incorrect;
    return AnswerOptionState.defaultState;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CupertinoActivityIndicator(radius: 16)),
      );
    }
    final GeneralQuestion question = _questions[_index];
    final AppThemeTokens tokens = context.tokens;
    return Scaffold(
      appBar: AppHeader(
        title: widget.survival
            ? 'Survival Run'
            : 'Casual Level ${widget.casualLevel}',
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: _revealed
            ? PrimaryButton(
                label: _lives == 0 ? 'END RUN' : 'NEXT QUESTION',
                icon: Icons.arrow_forward_rounded,
                onPressed: _next,
              )
            : const SizedBox.shrink(),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    '${_index + 1} / ${_questions.length}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Flexible(
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 4,
                      children: widget.survival
                          ? <Widget>[
                              StatChip(
                                icon: Icons.favorite_rounded,
                                label: '$_lives',
                                color: tokens.danger,
                              ),
                              StatChip(
                                icon: Icons.local_fire_department_rounded,
                                label: '$_streak',
                                color: tokens.gold,
                              ),
                              StatChip(
                                icon: Icons.timer_rounded,
                                label: '${_secondsLeft}s',
                              ),
                            ]
                          : const <Widget>[
                              StatChip(
                                icon: Icons.self_improvement_rounded,
                                label: 'RELAXED PLAY',
                              ),
                            ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AppProgressBar(
                value: (_index + 1) / _questions.length,
                semanticLabel: 'Question progress',
              ),
              if (widget.survival) ...<Widget>[
                const SizedBox(height: 10),
                AppProgressBar(
                  value: _secondsLeft / _questionSeconds,
                  color: _secondsLeft <= 5 ? tokens.danger : tokens.primary,
                  semanticLabel: 'Time remaining',
                ),
              ],
              const SizedBox(height: 20),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (Widget child, Animation<double> animation) {
                  final Animation<Offset> offset = Tween<Offset>(
                    begin: const Offset(0.04, 0),
                    end: Offset.zero,
                  ).animate(animation);
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(position: offset, child: child),
                  );
                },
                child: Column(
                  key: ValueKey<int>(_index),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      question.prompt,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 24),
                    for (final QuestionChoice choice
                        in question.choices) ...<Widget>[
                      AnswerOptionButton(
                        label: choice.text,
                        state: _stateFor(choice),
                        onTap: () => _answer(choice),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurvivalCountdownDialog extends StatefulWidget {
  const _SurvivalCountdownDialog({required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<_SurvivalCountdownDialog> createState() =>
      _SurvivalCountdownDialogState();
}

class _SurvivalCountdownDialogState extends State<_SurvivalCountdownDialog> {
  Timer? _timer;
  int _secondsLeft = 3;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (_secondsLeft == 1) {
        timer.cancel();
        widget.onComplete();
        return;
      }
      setState(() => _secondsLeft--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: const Icon(Icons.shield_rounded),
    title: const Text('SURVIVAL STARTS IN'),
    content: Text(
      '$_secondsLeft',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.displayMedium,
    ),
  );
}

class _ModeResultScreen extends StatelessWidget {
  const _ModeResultScreen({
    required this.survival,
    required this.score,
    required this.total,
    this.casualLevel,
  });
  final bool survival;
  final int score;
  final int total;
  final int? casualLevel;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const AppHeader(title: 'Results'),
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                survival ? Icons.shield_rounded : Icons.star_rounded,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                '$score / $total',
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 8),
              Text(
                survival
                    ? 'Survival score'
                    : 'Casual Level $casualLevel complete',
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'HOME',
                expand: false,
                onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil(
                  '/home',
                  (Route<dynamic> route) => false,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
