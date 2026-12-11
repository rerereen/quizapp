import 'dart:async';
import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/general_question_model.dart';
import '../../models/history_quiz_models.dart';
import '../../models/quiz_result.dart';
import '../../services/general_question_data_service.dart';
import '../../services/history_quiz_data_service.dart';
import '../../services/sound_service.dart';
import '../../services/stats_service.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/common/common.dart';
import '../../widgets/common/confirm_leave_dialog.dart';

const List<String> _casualLevelNames = <String>[
  'Amamperez',
  'Bacag',
  'Barangobong',
  'Barraca',
  'Capulaan',
  'Caramutan',
  'La Paz',
  'Labit',
  'Lipay',
  'Lomboy',
  'Piaz (Plaza)',
  'Puelay',
  'San Blas',
  'San Nicolas',
  'Tombod',
  'Unzad',
  'Zone I (Poblacion)',
  'Zone II (Poblacion)',
  'Zone III (Poblacion)',
  'Zone IV (Poblacion)',
  'Zone V (Poblacion)',
];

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
          itemCount: _casualLevelNames.length,
          itemBuilder: (BuildContext context, int index) => LevelCard(
            icon: Icons.menu_book_rounded,
            title: _casualLevelNames[index],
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
  static const int _maxSurvivalLives = 5;

  final Random _random = Random();
  final ScrollController _scrollController = ScrollController();
  List<GeneralQuestion> _questions = <GeneralQuestion>[];
  int _index = 0;
  int _score = 0;
  int _correctCount = 0;
  int _lives = _maxSurvivalLives;
  int _streak = 0;
  int _bestStreak = 0;
  int _secondsLeft = _questionSeconds;
  Timer? _questionTimer;
  bool _loading = true;
  bool _ready = false;
  bool _answered = false;
  bool _revealed = false;
  bool _confirmingLeave = false;
  QuestionChoice? _selectedChoice;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  @override
  void dispose() {
    _questionTimer?.cancel();
    _scrollController.dispose();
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
      if (widget.casualLevel! > 10) {
        final VillasisHistoryData history = await const HistoryQuizDataService()
            .load('assets/data/villasis_history.json');
        final List<GeneralQuestion> storyQuestions = history.chapters
            .expand((HistoryChapter chapter) => chapter.questions)
            .map(
              (HistoryQuestion question) => GeneralQuestion(
                id: question.id,
                difficulty: '',
                prompt: question.prompt,
                choices: question.choices,
                correctChoiceId: question.correctChoiceId,
                explanation: question.feedbackCorrect,
              ),
            )
            .toList(growable: false);
        if (storyQuestions.length < 10) {
          throw StateError('Not enough questions available for this quiz.');
        }
        final int firstQuestion =
            ((widget.casualLevel! - 11) * 10) % storyQuestions.length;
        _questions = List<GeneralQuestion>.generate(
          10,
          (int index) =>
              storyQuestions[(firstQuestion + index) % storyQuestions.length],
          growable: false,
        );
      } else {
        _questions = pool.skip(start).take(10).toList(growable: false);
      }
    }
    if (_questions.isEmpty || (!widget.survival && _questions.length != 10)) {
      throw StateError('Not enough questions available for this quiz.');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _startSurvival() async {
    setState(() => _ready = true);
    final bool leave = await _showSurvivalCountdown();
    if (!mounted) return;
    if (leave) {
      Navigator.of(context).pop();
    } else {
      _startQuestionTimer();
    }
  }

  Future<bool> _showSurvivalCountdown() async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const _SurvivalCountdownDialog(),
        ) ??
        false;
  }

  // Survival mode only: auto-fail the question when time runs out.
  void _startQuestionTimer({bool reset = true}) {
    _questionTimer?.cancel();
    if (!widget.survival) return;
    if (reset) setState(() => _secondsLeft = _questionSeconds);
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

  Future<void> _leaveQuiz() async {
    if (_confirmingLeave) return;
    _confirmingLeave = true;
    final bool timerWasRunning = _questionTimer?.isActive ?? false;
    _questionTimer?.cancel();
    try {
      final bool leave = await confirmLeave(
        context,
        title: widget.survival ? 'Leave survival run?' : 'Leave casual level?',
        message: 'Your unfinished attempt will be discarded.',
      );
      if (!mounted) return;
      if (leave) {
        Navigator.of(context).pop();
      } else if (timerWasRunning && !_answered) {
        _startQuestionTimer(reset: false);
      }
    } finally {
      _confirmingLeave = false;
    }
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
          if (widget.survival &&
              _streak % 5 == 0 &&
              _lives < _maxSurvivalLives) {
            _lives++;
          }
          _score += 1 + (_streak ~/ 5);
        } else {
          _streak = 0;
          if (widget.survival) _lives--;
        }
      });
    });
  }

  void _next() {
    if (!_revealed) return;
    _revealed = false;
    if (_lives == 0 || _index == _questions.length - 1) {
      final QuizResult result = QuizResult(
        mode: widget.survival ? QuizMode.survival : QuizMode.casual,
        correct: _correctCount,
        total: _index + 1,
      );
      unawaited(
        StatsService.instance.recordStandardQuiz(
          survival: widget.survival,
          correct: _correctCount,
          total: _index + 1,
          bestStreak: _bestStreak,
          knowledgePoints: result.knowledgePoints,
        ),
      );
      scheduleMicrotask(
        () =>
            unawaited(SoundService.instance.play(SoundEffect.chapterComplete)),
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => _ModeResultScreen(
            survival: widget.survival,
            score: _score,
            correct: _correctCount,
            total: _index + 1,
            casualLevelName: widget.survival
                ? null
                : _casualLevelNames[widget.casualLevel! - 1],
          ),
        ),
      );
      return;
    }
    setState(() {
      _index++;
      _answered = false;
      _selectedChoice = null;
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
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
    return PopScope(
      canPop: _loading || (widget.survival && !_ready),
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _leaveQuiz();
      },
      child: _buildScreen(context),
    );
  }

  Widget _buildScreen(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CupertinoActivityIndicator(radius: 16)),
      );
    }
    if (widget.survival && !_ready) {
      return Scaffold(
        appBar: const AppHeader(title: 'Survival Mode'),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Ready for Survival?',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'You have $_maxSurvivalLives lives and 15 seconds per question. '
                    'Earn a life back for every 5 correct answers in a row, '
                    'up to $_maxSurvivalLives lives.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: 'I\'M READY',
                    expand: false,
                    onPressed: _startSurvival,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final GeneralQuestion question = _questions[_index];
    final AppThemeTokens tokens = context.tokens;
    return Scaffold(
      appBar: AppHeader(
        title: widget.survival
            ? 'Survival Run'
            : _casualLevelNames[widget.casualLevel! - 1],
      ),
      bottomNavigationBar: _revealed
          ? SafeArea(
              minimum: const EdgeInsets.all(16),
              child: PrimaryButton(
                label: _lives == 0 ? 'END RUN' : 'NEXT QUESTION',
                icon: Icons.arrow_forward_rounded,
                onPressed: _next,
              ),
            )
          : null,
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  Text(
                    '${_index + 1} / ${_questions.length}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  if (widget.survival) ...<Widget>[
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
                  ] else
                    const StatChip(
                      icon: Icons.self_improvement_rounded,
                      label: 'RELAXED PLAY',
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
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: tokens.paper,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(color: tokens.border),
                      ),
                      child: Text(
                        question.prompt,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    const SizedBox(height: 20),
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
  const _SurvivalCountdownDialog();

  @override
  State<_SurvivalCountdownDialog> createState() =>
      _SurvivalCountdownDialogState();
}

class _SurvivalCountdownDialogState extends State<_SurvivalCountdownDialog> {
  Timer? _timer;
  int _secondsLeft = 3;
  bool _confirmingLeave = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (_secondsLeft == 1) {
        timer.cancel();
        Navigator.of(context).pop(false);
        return;
      }
      setState(() => _secondsLeft--);
    });
  }

  Future<void> _leaveCountdown() async {
    if (_confirmingLeave) return;
    _confirmingLeave = true;
    _timer?.cancel();
    try {
      final bool leave = await confirmLeave(
        context,
        title: 'Leave survival run?',
        message: 'Your unfinished attempt will be discarded.',
      );
      if (!mounted) return;
      if (leave) {
        Navigator.of(context).pop(true);
      } else {
        _startTimer();
      }
    } finally {
      _confirmingLeave = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (bool didPop, Object? result) {
      if (!didPop) _leaveCountdown();
    },
    child: AlertDialog(
      icon: const Icon(Icons.shield_rounded),
      title: const Text('SURVIVAL STARTS IN'),
      content: Text(
        '$_secondsLeft',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.displayMedium,
      ),
    ),
  );
}

class _ModeResultScreen extends StatelessWidget {
  const _ModeResultScreen({
    required this.survival,
    required this.score,
    required this.correct,
    required this.total,
    this.casualLevelName,
  });
  final bool survival;
  final int score;
  final int correct;
  final int total;
  final String? casualLevelName;
  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    final QuizResult result = QuizResult(
      mode: survival ? QuizMode.survival : QuizMode.casual,
      correct: correct,
      total: total,
    );
    return Scaffold(
      appBar: const AppHeader(title: 'Results'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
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
                  '$correct / $total',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 8),
                Text(
                  survival ? 'Correct answers' : '$casualLevelName complete',
                ),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _ResultMetricCard(
                        label: 'KNOWLEDGE POINTS',
                        value: '${result.knowledgePointsLabel} KP',
                        color: tokens.gold,
                        textColor: tokens.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ResultMetricCard(
                        label: 'STREAK SCORE',
                        value: '$score',
                        color: tokens.primary,
                        textColor: tokens.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Accuracy: ${result.accuracyPercent}%'),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'HOME',
                  expand: false,
                  onPressed: () =>
                      Navigator.of(context).pushNamedAndRemoveUntil(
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
}

class _ResultMetricCard extends StatelessWidget {
  const _ResultMetricCard({
    required this.label,
    required this.value,
    required this.color,
    required this.textColor,
  });

  final String label;
  final String value;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 92),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: color.withValues(alpha: 0.55)),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: textColor,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: textColor,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}
