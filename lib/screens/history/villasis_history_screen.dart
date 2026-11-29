import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/history_quiz_models.dart';
import '../../services/history_progress_service.dart';
import '../../services/history_quiz_data_service.dart';
import '../../services/settings_service.dart';
import '../../services/sound_service.dart';
import '../../services/stats_service.dart';
import '../../services/story_narration_service.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/common/common.dart';
import 'story_chat_widgets.dart';

final RouteObserver<ModalRoute<dynamic>> historyRouteObserver =
    RouteObserver<ModalRoute<dynamic>>();

class VillasisHistoryScreen extends StatefulWidget {
  const VillasisHistoryScreen({
    super.key,
    this.assetPath = 'assets/data/villasis_history.json',
    this.narrationController,
    this.chapterIndex,
  });

  static const String routeName = '/villasis-history';

  final String assetPath;
  final StoryNarrationController? narrationController;
  final int? chapterIndex;

  @override
  State<VillasisHistoryScreen> createState() => _VillasisHistoryScreenState();
}

class _VillasisHistoryScreenState extends State<VillasisHistoryScreen>
    with WidgetsBindingObserver, RouteAware {
  static const int _livesPerLevel = 3;

  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessage> _messages = <_ChatMessage>[];
  final List<int> _chapterScores = <int>[];
  VillasisHistoryData? _data;
  int _chapterIndex = 0;
  int _questionIndex = 0;
  int _narrationIndex = 0;
  int _introIndex = 0;
  int _reactionKey = 0;
  int _livesRemaining = _livesPerLevel;
  bool _isIntroStage = false;
  bool _isNarrationStage = true;
  bool _showChoices = false;
  bool _isLoading = true;
  bool _awaitingAnswerContinue = false;
  bool _awaitingLevelContinue = false;
  bool _awaitingFinish = false;
  bool _livesWarningShown = false;
  bool? _answerWasCorrect;
  String? _loadError;
  int _pendingGuideMessages = 0;
  Future<void> _guideMessageQueue = Future<void>.value();
  QuestionChoice? _selectedChoice;
  late final StoryNarrationController _narration;
  StoryPassage? _currentPassage;
  bool _routeActive = true;
  bool _appActive = true;
  ModalRoute<dynamic>? _route;

  bool get _screenActive => _routeActive && _appActive;
  bool get _livesActive =>
      SettingsService.instance.livesEnabled && _chapterIndex > 0;

  @override
  void initState() {
    super.initState();
    _narration = widget.narrationController ?? StoryNarrationService();
    SettingsService.instance.addListener(_settingsChanged);
    WidgetsBinding.instance.addObserver(this);
    _loadStory();
  }

  void _settingsChanged() {
    if (!SettingsService.instance.narrationEnabled) _narration.stop();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (!_appActive) _narration.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    if (route != _route) {
      historyRouteObserver.unsubscribe(this);
      _route = route;
      if (route != null) historyRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    _routeActive = false;
    _narration.stop();
  }

  @override
  void didPopNext() {
    _routeActive = true;
  }

  Future<void> _loadStory() async {
    try {
      final VillasisHistoryData data = await const HistoryQuizDataService()
          .load(widget.assetPath);
      if (data.chapters.isEmpty ||
          data.chapters.any(
            (HistoryChapter chapter) => chapter.questions.isEmpty,
          )) {
        throw const FormatException('The story has no playable levels.');
      }

      await HistoryProgress.clearIfScoreCountDiffers(
        data.id,
        data.chapters.length,
      );
      final int? selectedChapter = widget.chapterIndex;
      if (selectedChapter != null) {
        final int completed = await HistoryProgress.completedChapters(data.id);
        if (selectedChapter < 0 ||
            selectedChapter >= data.chapters.length ||
            selectedChapter > completed) {
          if (mounted) {
            setState(() {
              _loadError = 'This level is not unlocked yet.';
              _isLoading = false;
            });
          }
          return;
        }
      }

      final HistoryProgress? saved = selectedChapter == null
          ? await HistoryProgress.load(data.id)
          : null;
      if (!mounted) return;
      setState(() {
        _data = data;
        _chapterScores.addAll(List<int>.filled(data.chapters.length, 0));
        _isLoading = false;
      });

      if (selectedChapter != null) {
        _chapterIndex = selectedChapter;
        await _playChapter();
      } else if (saved != null &&
          saved.chapterIndex >= 0 &&
          saved.chapterIndex < data.chapters.length) {
        await _resumeFromProgress(saved);
      } else {
        if (saved != null) await HistoryProgress.clear(data.id);
        if (data.introduction.isNotEmpty) {
          await _playIntroduction();
        } else {
          await _playChapter();
        }
      }
    } on FormatException catch (error) {
      _showLoadError('The story data is invalid: $error');
    } on FlutterError catch (error) {
      _showLoadError('The story could not be loaded: $error');
    }
  }

  void _showLoadError(String message) {
    if (!mounted) return;
    setState(() {
      _loadError = message;
      _isLoading = false;
    });
  }

  Future<void> _resumeFromProgress(HistoryProgress saved) async {
    final VillasisHistoryData data = _data!;
    final HistoryChapter chapter = data.chapters[saved.chapterIndex];
    final bool hasNarration =
        saved.isNarrationStage && chapter.narration.isNotEmpty;
    setState(() {
      _chapterIndex = saved.chapterIndex;
      _questionIndex = chapter.questions.isEmpty
          ? 0
          : saved.questionIndex.clamp(0, chapter.questions.length - 1).toInt();
      _narrationIndex = hasNarration
          ? saved.narrationIndex.clamp(0, chapter.narration.length - 1).toInt()
          : 0;
      _isNarrationStage = hasNarration;
      _livesRemaining = saved.livesRemaining.clamp(0, _livesPerLevel).toInt();
      for (
        int index = 0;
        index < saved.scores.length && index < _chapterScores.length;
        index++
      ) {
        _chapterScores[index] = saved.scores[index];
      }
    });
    await _addGuideMessage(
      'Welcome back. Let us continue Level ${_chapterIndex + 1}: '
      '${chapter.title}.',
      kind: StoryMessageKind.label,
    );
    await _showLivesWarningIfNeeded();
    if (_isNarrationStage) {
      await _addStoryPassage(chapter.narration[_narrationIndex]);
    } else {
      await _askCurrentQuestion();
    }
  }

  Future<void> _playIntroduction() async {
    setState(() {
      _isIntroStage = true;
      _introIndex = 0;
    });
    await _addStoryPassage(_data!.introduction.first);
  }

  Future<void> _showNextIntro() async {
    if (!_isIntroStage || _pendingGuideMessages > 0) return;
    _stopPassage();
    HapticFeedback.selectionClick();
    final List<StoryPassage> introduction = _data!.introduction;
    if (_introIndex + 1 < introduction.length) {
      setState(() => _introIndex++);
      await _addStoryPassage(introduction[_introIndex]);
      return;
    }
    setState(() => _isIntroStage = false);
    await _playChapter();
  }

  Future<void> _playChapter() async {
    final HistoryChapter chapter = _data!.chapters[_chapterIndex];
    setState(() {
      _messages.clear();
      _isNarrationStage = true;
      _narrationIndex = 0;
      _questionIndex = 0;
      _showChoices = false;
      _awaitingAnswerContinue = false;
      _selectedChoice = null;
      _answerWasCorrect = null;
      _livesRemaining = _livesPerLevel;
    });
    await _saveProgress();
    await _addGuideMessage(
      'Level ${_chapterIndex + 1}: ${chapter.title}',
      kind: StoryMessageKind.label,
    );
    await _showLivesWarningIfNeeded();
    if (chapter.narration.isEmpty) {
      setState(() => _isNarrationStage = false);
      await _askCurrentQuestion();
      return;
    }
    await _addStoryPassage(chapter.narration.first);
  }

  Future<void> _showNextNarration() async {
    if (!_isNarrationStage || _pendingGuideMessages > 0) return;
    _stopPassage();
    HapticFeedback.selectionClick();
    final HistoryChapter chapter = _data!.chapters[_chapterIndex];
    if (_narrationIndex + 1 < chapter.narration.length) {
      setState(() => _narrationIndex++);
      await _saveProgress();
      await _addStoryPassage(chapter.narration[_narrationIndex]);
      return;
    }

    setState(() {
      _isNarrationStage = false;
      _messages.removeWhere(
        (_ChatMessage message) => message.kind != StoryMessageKind.label,
      );
    });
    await _saveProgress();
    await _askCurrentQuestion();
  }

  Future<void> _askCurrentQuestion() async {
    final HistoryQuestion question =
        _data!.chapters[_chapterIndex].questions[_questionIndex];
    await _addGuideMessage(
      question.prompt,
      passage: StoryPassage(text: question.prompt, speak: true),
    );
    if (mounted) {
      setState(() => _showChoices = true);
      _scrollToLatest();
    }
  }

  Future<void> _addStoryPassage(StoryPassage passage) =>
      _addGuideMessage(passage.text, passage: passage);

  Future<void> _addGuideMessage(
    String text, {
    StoryMessageKind kind = StoryMessageKind.librarian,
    StoryPassage? passage,
    LibrarianReaction reaction = LibrarianReaction.none,
  }) async {
    if (!mounted) return;
    setState(() => _pendingGuideMessages++);
    _scrollToLatest();
    final Future<void> queuedMessage = _guideMessageQueue.then((_) {
      _displayGuideMessage(
        text,
        kind: kind,
        passage: passage,
        reaction: reaction,
      );
    });
    _guideMessageQueue = queuedMessage;
    try {
      await queuedMessage;
    } finally {
      if (mounted) {
        setState(() => _pendingGuideMessages--);
        _scrollToLatest();
      }
    }
  }

  void _displayGuideMessage(
    String text, {
    required StoryMessageKind kind,
    StoryPassage? passage,
    required LibrarianReaction reaction,
  }) {
    if (!mounted) return;
    setState(() {
      _currentPassage = passage;
      _messages.add(
        _ChatMessage(
          text: text,
          kind: kind,
          guideName: _data?.guideName ?? 'Female Librarian',
          reaction: reaction,
          reactionKey: _reactionKey,
        ),
      );
    });
    if (_screenActive &&
        passage != null &&
        passage.speak &&
        SettingsService.instance.narrationEnabled) {
      _narration.play(passage.text);
    }
    _scrollToLatest();
  }

  Future<void> _saveProgress() async {
    final VillasisHistoryData? data = _data;
    if (data == null || widget.chapterIndex != null) return;
    await HistoryProgress.save(
      data.id,
      HistoryProgress(
        chapterIndex: _chapterIndex,
        questionIndex: _questionIndex,
        narrationIndex: _narrationIndex,
        isNarrationStage: _isNarrationStage,
        scores: _chapterScores,
        livesRemaining: _livesRemaining,
      ),
    );
  }

  void _selectAnswer(QuestionChoice choice) {
    if (!_showChoices || _answerWasCorrect != null) return;
    setState(() => _selectedChoice = choice);
  }

  Future<void> _submitAnswer() async {
    final QuestionChoice? choice = _selectedChoice;
    if (!_showChoices || choice == null || _answerWasCorrect != null) return;
    _stopPassage();
    final HistoryQuestion question =
        _data!.chapters[_chapterIndex].questions[_questionIndex];
    final bool isCorrect = choice.id == question.correctChoiceId;
    final bool lostLastLife =
        _livesActive && !isCorrect && _livesRemaining == 1;
    HapticFeedback.lightImpact();
    unawaited(
      SoundService.instance.play(
        isCorrect ? SoundEffect.correctAnswer : SoundEffect.incorrectAnswer,
      ),
    );
    setState(() {
      _answerWasCorrect = isCorrect;
      _awaitingAnswerContinue = true;
      _reactionKey++;
      if (isCorrect) _chapterScores[_chapterIndex]++;
      if (_livesActive && !isCorrect) _livesRemaining--;
    });
    HapticFeedback.selectionClick();

    final String feedback = isCorrect
        ? question.feedbackCorrect
        : question.feedbackIncorrect;
    setState(() {
      _messages.add(
        _ChatMessage(
          text: choice.text,
          kind: StoryMessageKind.player,
          guideName: '',
        ),
      );
    });
    _scrollToLatest();
    await _addGuideMessage(
      feedback,
      passage: StoryPassage(text: feedback, speak: true),
      reaction: isCorrect
          ? LibrarianReaction.correct
          : LibrarianReaction.incorrect,
    );
    if (lostLastLife && mounted) {
      _stopPassage();
      await _showLivesDialog(
        title: 'OUT OF HEARTS',
        message:
            'You used all three hearts. Let us start Level '
            '${_chapterIndex + 1} again from Question 1.',
        buttonLabel: 'RESTART LEVEL',
      );
      if (mounted) await _restartCurrentQuizSequence();
    }
  }

  Future<void> _showLivesWarningIfNeeded() async {
    if (!mounted ||
        !SettingsService.instance.livesEnabled ||
        _chapterIndex == 0 ||
        _livesWarningShown) {
      return;
    }
    _livesWarningShown = true;
    await _showLivesDialog(
      title: 'A NOTE FROM THE LIBRARIAN',
      message:
          'From Level 2 onward, you have three hearts. Each submitted wrong '
          'answer uses one heart. Lose all three and this level restarts '
          'from Question 1. Hearts refill when you reach the next level.',
      buttonLabel: 'I UNDERSTAND',
    );
  }

  Future<void> _showLivesDialog({
    required String title,
    required String message,
    required String buttonLabel,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => Dialog(
        backgroundColor: const Color(0xFFFFF8E9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const LibrarianPortrait(size: 88),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: const Color(0xFF684326),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF342619),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              StoryWoodButton(
                label: buttonLabel,
                icon: Icons.favorite_rounded,
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _restartCurrentQuizSequence() async {
    final HistoryChapter chapter = _data!.chapters[_chapterIndex];
    setState(() {
      _chapterScores[_chapterIndex] = 0;
      _questionIndex = 0;
      _narrationIndex = 0;
      _isNarrationStage = false;
      _showChoices = false;
      _awaitingAnswerContinue = false;
      _awaitingLevelContinue = false;
      _awaitingFinish = false;
      _selectedChoice = null;
      _answerWasCorrect = null;
      _livesRemaining = _livesPerLevel;
      _messages.clear();
    });
    await _saveProgress();
    await _addGuideMessage(
      'Level ${_chapterIndex + 1}: ${chapter.title}',
      kind: StoryMessageKind.label,
    );
    await _askCurrentQuestion();
  }

  AnswerOptionState _answerStateFor(
    QuestionChoice choice,
    HistoryQuestion question,
  ) {
    final QuestionChoice? selected = _selectedChoice;
    if (selected == null) return AnswerOptionState.defaultState;
    if (choice.id == selected.id) {
      if (_answerWasCorrect == null) return AnswerOptionState.selected;
      return _answerWasCorrect == true
          ? AnswerOptionState.correct
          : AnswerOptionState.incorrect;
    }
    if (_answerWasCorrect == false && choice.id == question.correctChoiceId) {
      return AnswerOptionState.correct;
    }
    return AnswerOptionState.defaultState;
  }

  Future<void> _continueAfterAnswer() async {
    if (!_awaitingAnswerContinue || _pendingGuideMessages > 0) return;
    _stopPassage();
    setState(() {
      _awaitingAnswerContinue = false;
      _showChoices = false;
      _selectedChoice = null;
      _answerWasCorrect = null;
    });
    final HistoryChapter chapter = _data!.chapters[_chapterIndex];
    if (_questionIndex + 1 < chapter.questions.length) {
      setState(() => _questionIndex++);
      await _saveProgress();
      await _askCurrentQuestion();
      return;
    }
    await _completeLevel();
  }

  Future<void> _completeLevel() async {
    final VillasisHistoryData data = _data!;
    final HistoryChapter chapter = data.chapters[_chapterIndex];
    await HistoryProgress.completeChapter(data.id, _chapterIndex);
    unawaited(StatsService.instance.recordHistoryChapterComplete());

    setState(() {
      _awaitingLevelContinue = true;
      _reactionKey++;
    });
    if (chapter.transition.isNotEmpty) {
      for (final StoryPassage passage in chapter.transition) {
        await _addStoryPassage(passage);
      }
    }
    await _addGuideMessage(
      'LEVEL ${_chapterIndex + 1} COMPLETE',
      kind: StoryMessageKind.label,
    );

    if (_chapterIndex == data.chapters.length - 1 &&
        widget.chapterIndex == null) {
      setState(() {
        _awaitingLevelContinue = false;
        _awaitingFinish = true;
      });
      for (final StoryPassage passage in data.completion) {
        await _addGuideMessage(
          passage.text,
          passage: passage,
          reaction: LibrarianReaction.finale,
        );
      }
    }
  }

  Future<void> _continueAfterLevel() async {
    if (!_awaitingLevelContinue || _pendingGuideMessages > 0) return;
    _stopPassage();
    if (widget.chapterIndex != null) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    if (_chapterIndex + 1 >= _data!.chapters.length) return;
    setState(() {
      _awaitingLevelContinue = false;
      _chapterIndex++;
      _questionIndex = 0;
      _isNarrationStage = true;
      _narrationIndex = 0;
    });
    await _playChapter();
  }

  Future<void> _finishStory() async {
    if (!_awaitingFinish || _pendingGuideMessages > 0) return;
    _stopPassage();
    final VillasisHistoryData data = _data!;
    await HistoryProgress.clearResume(data.id);
    await StatsService.instance.recordHistoryQuizComplete();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => HistorySummaryScreen(
          data: data,
          chapterScores: List<int>.unmodifiable(_chapterScores),
        ),
      ),
    );
  }

  void _stopPassage() {
    _currentPassage = null;
    _narration.stop();
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  int get _totalQuestions => _data!.chapters.fold<int>(
    0,
    (int sum, HistoryChapter chapter) => sum + chapter.questions.length,
  );

  int get _completedQuestions {
    int completed = 0;
    for (int index = 0; index < _chapterIndex; index++) {
      completed += _data!.chapters[index].questions.length;
    }
    completed += _questionIndex;
    if (_awaitingAnswerContinue) completed++;
    if (_awaitingLevelContinue || _awaitingFinish) {
      completed +=
          _data!.chapters[_chapterIndex].questions.length -
          _questionIndex -
          (_awaitingAnswerContinue ? 1 : 0);
    }
    return completed;
  }

  double get _progress =>
      _totalQuestions == 0 ? 0 : _completedQuestions / _totalQuestions;

  Widget _buildControls(HistoryQuestion? question) {
    if (_showChoices && question != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final QuestionChoice choice in question.choices) ...<Widget>[
            AnswerOptionButton(
              label: choice.text,
              state: _answerStateFor(choice, question),
              onTap: _answerWasCorrect == null
                  ? () => _selectAnswer(choice)
                  : null,
            ),
            const SizedBox(height: 8),
          ],
          if (_selectedChoice != null) ...<Widget>[
            const SizedBox(height: 4),
            StoryWoodButton(
              label: _awaitingAnswerContinue
                  ? (_questionIndex + 1 <
                            _data!.chapters[_chapterIndex].questions.length
                        ? 'NEXT QUESTION'
                        : 'COMPLETE LEVEL')
                  : 'CONTINUE',
              icon: Icons.arrow_forward_rounded,
              soundOnTap: _awaitingAnswerContinue,
              onPressed: _pendingGuideMessages > 0
                  ? null
                  : _awaitingAnswerContinue
                  ? _continueAfterAnswer
                  : _submitAnswer,
            ),
          ],
        ],
      );
    }

    if (_awaitingFinish) {
      return StoryWoodButton(
        label: 'FINISH',
        icon: Icons.auto_awesome_rounded,
        onPressed: _pendingGuideMessages > 0 ? null : _finishStory,
      );
    }
    if (_awaitingLevelContinue) {
      final bool lastLevel =
          _chapterIndex + 1 >= _data!.chapters.length ||
          widget.chapterIndex != null;
      return StoryWoodButton(
        label: lastLevel ? 'FINISH LEVEL' : 'NEXT LEVEL',
        icon: Icons.arrow_forward_rounded,
        onPressed: _pendingGuideMessages > 0 ? null : _continueAfterLevel,
      );
    }
    if (_isIntroStage || _isNarrationStage) {
      return StoryWoodButton(
        label: _advanceButtonLabel(),
        icon: Icons.arrow_forward_rounded,
        onPressed: _pendingGuideMessages > 0
            ? null
            : _isIntroStage
            ? _showNextIntro
            : _showNextNarration,
      );
    }
    return const SizedBox.shrink();
  }

  String _advanceButtonLabel() {
    if (_isIntroStage) {
      return _introIndex + 1 >= _data!.introduction.length
          ? 'START LEVEL 1'
          : 'NEXT';
    }
    return _narrationIndex + 1 >=
            _data!.chapters[_chapterIndex].narration.length
        ? 'START LEVEL QUIZ'
        : 'NEXT';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    historyRouteObserver.unsubscribe(this);
    SettingsService.instance.removeListener(_settingsChanged);
    _narration.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: StoryBackdrop(
          child: const Center(
            child: CupertinoActivityIndicator(radius: 17, color: Colors.white),
          ),
        ),
      );
    }
    if (_loadError != null || _data == null) {
      return Scaffold(
        body: StoryBackdrop(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _loadError ?? 'Unable to load the story.',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: Colors.white),
              ),
            ),
          ),
        ),
      );
    }

    final HistoryChapter chapter = _data!.chapters[_chapterIndex];
    final HistoryQuestion? question = _showChoices
        ? chapter.questions[_questionIndex]
        : null;
    final int displayQuestion = (_awaitingLevelContinue || _awaitingFinish)
        ? chapter.questions.length
        : _questionIndex + 1;
    final Widget controls = _buildControls(question);
    final int currentGuideIndex = _messages.lastIndexWhere(
      (_ChatMessage message) => message.kind == StoryMessageKind.librarian,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: StoryBackdrop(
        dark: true,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 16, 10),
                    child: Row(
                      children: <Widget>[
                        IconButton(
                          tooltip: 'Back to library',
                          enableFeedback: false,
                          onPressed: SoundService.instance.wrapTap(
                            () => Navigator.of(context).maybePop(),
                          ),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const Expanded(
                          child: Text(
                            'VILLAQUIZ',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFFFE6A6),
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.15,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Stop narration',
                          enableFeedback: false,
                          onPressed: _narration.isPlaying
                              ? SoundService.instance.wrapTap(_narration.stop)
                              : null,
                          icon: Icon(
                            _narration.isPlaying
                                ? Icons.volume_off_rounded
                                : Icons.volume_up_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: StoryProgressPanel(
                      level: _chapterIndex + 1,
                      levelCount: _data!.chapters.length,
                      question: displayQuestion,
                      questionCount: chapter.questions.length,
                      progress: _progress,
                      showLives: _livesActive,
                      livesRemaining: _livesRemaining,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      itemCount: _messages.length,
                      itemBuilder: (BuildContext context, int index) {
                        final _ChatMessage message = _messages[index];
                        return StoryMessageBubble(
                          key: message.key,
                          text: message.text,
                          kind: message.kind,
                          guideName: message.guideName,
                          isSpeaking:
                              index == currentGuideIndex &&
                              _narration.isPlaying,
                          reaction: index == currentGuideIndex
                              ? message.reaction
                              : LibrarianReaction.none,
                          reactionKey: message.reactionKey,
                        );
                      },
                    ),
                  ),
                  if (_currentPassage?.speak == true)
                    ListenableBuilder(
                      listenable: _narration,
                      builder: (BuildContext context, Widget? child) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFFFE6A6),
                            enableFeedback: false,
                          ),
                          onPressed: !SettingsService.instance.narrationEnabled
                              ? null
                              : SoundService.instance.wrapTap(() {
                                  if (_narration.isPlaying) {
                                    _narration.stop();
                                  } else if (_screenActive) {
                                    _narration.play(_currentPassage!.text);
                                  }
                                }),
                          icon: Icon(
                            _narration.isPlaying
                                ? Icons.stop_rounded
                                : Icons.play_arrow_rounded,
                          ),
                          label: Text(
                            _narration.isPlaying
                                ? 'Stop narration'
                                : 'Play narration',
                          ),
                        ),
                      ),
                    ),
                  ListenableBuilder(
                    listenable: _narration,
                    builder: (BuildContext context, Widget? child) =>
                        _narration.isUnavailable
                        ? const Padding(
                            padding: EdgeInsets.only(bottom: 4),
                            child: Text(
                              'Narration is unavailable on this device.',
                              style: TextStyle(color: Colors.white),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  if (controls is! SizedBox)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: controls,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HistorySummaryScreen extends StatelessWidget {
  const HistorySummaryScreen({
    super.key,
    required this.data,
    required this.chapterScores,
  });

  final VillasisHistoryData data;
  final List<int> chapterScores;

  @override
  Widget build(BuildContext context) {
    final int total = data.chapters.fold<int>(
      0,
      (int sum, HistoryChapter chapter) => sum + chapter.questions.length,
    );
    final int correct = chapterScores.fold<int>(
      0,
      (int sum, int score) => sum + score,
    );
    final int incorrect = total - correct;
    final AppThemeTokens tokens = context.tokens;

    return Scaffold(
      body: StoryBackdrop(
        dark: true,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  decoration: BoxDecoration(
                    color: const Color(0xF9FFF8E9),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: const Color(0xFFE2C17D),
                      width: 1.5,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const LibrarianPortrait(
                        size: 132,
                        reaction: LibrarianReaction.finale,
                        glow: true,
                      ),
                      const SizedBox(height: 22),
                      Text(
                        'YOU HAVE COMPLETED VILLAQUIZ!',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: tokens.primary,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        '$correct / $total',
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(
                              color: const Color(0xFF684326),
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const Text(
                        'FINAL SCORE',
                        style: TextStyle(
                          color: Color(0xFF846744),
                          letterSpacing: 1.6,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _ScoreCard(
                              label: 'CORRECT',
                              value: '$correct',
                              color: tokens.success,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ScoreCard(
                              label: 'INCORRECT',
                              value: '$incorrect',
                              color: tokens.danger,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        data.completionQuote,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: const Color(0xFF684326),
                              fontStyle: FontStyle.italic,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        data.completionThankYou,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF604B35),
                        ),
                      ),
                      const SizedBox(height: 24),
                      StoryWoodButton(
                        label: 'PLAY AGAIN',
                        icon: Icons.replay_rounded,
                        onPressed: () async {
                          await HistoryProgress.clear(data.id);
                          if (context.mounted) {
                            Navigator.of(context).pushReplacementNamed('/home');
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              letterSpacing: 0.7,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatMessage {
  _ChatMessage({
    required this.text,
    required this.kind,
    required this.guideName,
    this.reaction = LibrarianReaction.none,
    this.reactionKey = 0,
  });

  final String text;
  final StoryMessageKind kind;
  final String guideName;
  final LibrarianReaction reaction;
  final int reactionKey;
  final GlobalKey key = GlobalKey();
}
