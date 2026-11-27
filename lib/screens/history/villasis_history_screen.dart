import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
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
  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessage> _messages = <_ChatMessage>[];
  final List<int> _chapterScores = <int>[];
  VillasisHistoryData? _data;
  int _chapterIndex = 0;
  int _questionIndex = 0;
  int _narrationIndex = 0;
  int _introIndex = 0;
  bool _isIntroStage = false;
  bool _isNarrationStage = true;
  bool _showChoices = false;
  bool _isLoading = true;
  int _pendingGuideMessages = 0;
  Future<void> _guideMessageQueue = Future<void>.value();
  QuestionChoice? _revealedChoice;
  bool _revealCorrect = false;
  late final StoryNarrationController _narration;
  StoryPassage? _currentPassage;
  bool _routeActive = true;
  bool _appActive = true;
  ModalRoute<dynamic>? _route;

  bool get _screenActive => _routeActive && _appActive;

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
    if (state != AppLifecycleState.resumed) _narration.stop();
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

  void _stopPassage() {
    _currentPassage = null;
    _narration.stop();
  }

  Future<void> _loadStory() async {
    try {
      final VillasisHistoryData data = await const HistoryQuizDataService()
          .load(widget.assetPath);
      if (!mounted) return;
      setState(() {
        _data = data;
        _chapterScores.addAll(List<int>.filled(data.chapters.length, 0));
        _isLoading = false;
      });
      if (data.chapters.isEmpty ||
          data.chapters.any(
            (HistoryChapter chapter) => chapter.questions.isEmpty,
          )) {
        return;
      }
      if (widget.chapterIndex != null) {
        final int index = widget.chapterIndex!;
        final int completed = await HistoryProgress.completedChapters(data.id);
        if (!mounted) return;
        if (index < 0 || index >= data.chapters.length || index > completed) {
          setState(() => _data = null);
          return;
        }
        _chapterIndex = index;
        await _playChapter();
        return;
      }
      final HistoryProgress? saved = await HistoryProgress.load(data.id);
      if (!mounted) return;
      if (saved != null && saved.chapterIndex < data.chapters.length) {
        await _resumeFromProgress(saved);
        return;
      }
      if (data.introduction.isNotEmpty) {
        await _playIntroduction();
      } else {
        await _playChapter();
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _resumeFromProgress(HistoryProgress saved) async {
    final HistoryChapter chapter = _data!.chapters[saved.chapterIndex];
    final bool hasNarration =
        saved.isNarrationStage && chapter.narration.isNotEmpty;
    setState(() {
      _chapterIndex = saved.chapterIndex;
      _questionIndex = chapter.questions.isEmpty
          ? 0
          : saved.questionIndex.clamp(0, chapter.questions.length - 1);
      _narrationIndex = hasNarration
          ? saved.narrationIndex.clamp(0, chapter.narration.length - 1)
          : 0;
      _isNarrationStage = hasNarration;
      for (
        int i = 0;
        i < saved.scores.length && i < _chapterScores.length;
        i++
      ) {
        _chapterScores[i] = saved.scores[i];
      }
    });
    await _addGuideMessage(
      'Welcome back! Continuing Chapter ${_chapterIndex + 1}: ${chapter.title}',
      isLabel: true,
    );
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
    if (!_isIntroStage) return;
    _stopPassage();
    HapticFeedback.selectionClick();
    final List<StoryPassage> introduction = _data!.introduction;
    if (_introIndex + 1 < introduction.length) {
      setState(() => _introIndex++);
      await _addStoryPassage(introduction[_introIndex]);
      return;
    }
    setState(() {
      _isIntroStage = false;
      _messages.clear();
    });
    await _playChapter();
  }

  Future<void> _playChapter() async {
    final VillasisHistoryData data = _data!;
    final HistoryChapter chapter = data.chapters[_chapterIndex];
    setState(() {
      _isNarrationStage = true;
      _narrationIndex = 0;
    });
    await _saveProgress();
    await _addGuideMessage(
      'Chapter ${_chapterIndex + 1}: ${chapter.title}',
      isLabel: true,
    );
    if (chapter.narration.isEmpty) {
      setState(() => _isNarrationStage = false);
      await _askCurrentQuestion();
      return;
    }
    await _addStoryPassage(chapter.narration.first);
  }

  Future<void> _showNextNarration() async {
    if (!_isNarrationStage) {
      return;
    }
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
      _messages.clear();
    });
    await _saveProgress();
    await _askCurrentQuestion();
  }

  Future<void> _askCurrentQuestion() async {
    final HistoryQuestion question =
        _data!.chapters[_chapterIndex].questions[_questionIndex];
    await _addSpokenGuideMessage(question.prompt);
    if (mounted) {
      setState(() => _showChoices = true);
      _scrollToLatest();
    }
  }

  Future<void> _addStoryPassage(StoryPassage passage) =>
      _addGuideMessage(passage.text, passage: passage);

  Future<void> _addSpokenGuideMessage(String text) =>
      _addGuideMessage(text, passage: StoryPassage(text: text, speak: true));

  Future<void> _waitForNarration() async {
    if (!_narration.isPlaying) return;
    final Completer<void> finished = Completer<void>();
    void listener() {
      if (!_narration.isPlaying && !finished.isCompleted) {
        finished.complete();
      }
    }

    _narration.addListener(listener);
    try {
      listener();
      await finished.future;
    } finally {
      _narration.removeListener(listener);
    }
  }

  Future<void> _addGuideMessage(
    String text, {
    bool isLabel = false,
    StoryPassage? passage,
  }) async {
    if (!mounted) return;
    setState(() => _pendingGuideMessages++);
    final Future<void> queuedMessage = _guideMessageQueue.then(
      (_) => _displayGuideMessage(text, isLabel: isLabel, passage: passage),
    );
    _guideMessageQueue = queuedMessage;
    try {
      await queuedMessage;
    } finally {
      _pendingGuideMessages--;
      if (mounted) setState(() {});
    }
  }

  Future<void> _displayGuideMessage(
    String text, {
    bool isLabel = false,
    StoryPassage? passage,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    final Completer<void>? typingCompleter = isLabel ? null : Completer<void>();
    setState(() {
      _currentPassage = passage;
      _messages.add(
        _ChatMessage(
          text: text,
          guideName: _data?.guideName ?? '',
          isLabel: isLabel,
          typingCompleter: typingCompleter,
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
    if (typingCompleter != null) {
      await typingCompleter.future;
      if (mounted) _scrollToLatest();
    }
  }

  Future<void> _saveProgress() async {
    if (_data == null || widget.chapterIndex != null) return;
    await HistoryProgress.save(
      _data!.id,
      HistoryProgress(
        chapterIndex: _chapterIndex,
        questionIndex: _questionIndex,
        narrationIndex: _narrationIndex,
        isNarrationStage: _isNarrationStage,
        scores: _chapterScores,
      ),
    );
  }

  Future<void> _answer(QuestionChoice choice) async {
    if (!_showChoices || _revealedChoice != null) return;
    _stopPassage();
    final HistoryQuestion question =
        _data!.chapters[_chapterIndex].questions[_questionIndex];
    final bool isCorrect = choice.id == question.correctChoiceId;
    HapticFeedback.lightImpact();
    setState(() {
      _revealedChoice = choice;
      _revealCorrect = isCorrect;
    });
    isCorrect ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    unawaited(
      SoundService.instance.play(
        isCorrect ? SoundEffect.correctAnswer : SoundEffect.incorrectAnswer,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    setState(() {
      _showChoices = false;
      _revealedChoice = null;
      _messages.add(_ChatMessage(text: choice.text, isPlayer: true));
      if (isCorrect) _chapterScores[_chapterIndex]++;
    });

    _scrollToLatest();
    await _addSpokenGuideMessage(
      isCorrect ? question.feedbackCorrect : question.feedbackIncorrect,
    );
    if (!mounted) return;
    await _waitForNarration();
    if (!mounted) return;
    _stopPassage();
    if (_questionIndex + 1 < _data!.chapters[_chapterIndex].questions.length) {
      setState(() => _questionIndex++);
      await _saveProgress();
      await _askCurrentQuestion();
      return;
    }
    setState(() {});
    await HistoryProgress.completeChapter(_data!.id, _chapterIndex);
    if (!mounted) return;
    await _celebrateChapterComplete();
    if (!mounted) return;
    if (widget.chapterIndex != null) {
      Navigator.of(context).pop();
    } else if (_chapterIndex + 1 < _data!.chapters.length) {
      setState(() {
        _chapterIndex++;
        _questionIndex = 0;
        _messages.clear();
      });
      await _playChapter();
    } else {
      await HistoryProgress.clearResume(_data!.id);
      await StatsService.instance.recordHistoryQuizComplete();
      _showSummary();
    }
  }

  Future<void> _celebrateChapterComplete() async {
    if (!mounted) return;
    final HistoryChapter chapter = _data!.chapters[_chapterIndex];
    HapticFeedback.mediumImpact();
    unawaited(SoundService.instance.play(SoundEffect.chapterComplete));
    unawaited(StatsService.instance.recordHistoryChapterComplete());
    final int score = _chapterScores[_chapterIndex];
    final int total = chapter.questions.length;
    final int stars = total == 0
        ? 0
        : (score / total >= 0.99 ? 3 : (score / total >= 0.6 ? 2 : 1));
    await showAppSheet<void>(
      context: context,
      isDismissible: false,
      builder: (BuildContext context) => ChapterCompleteSheet(
        chapterTitle: chapter.title,
        stars: stars,
        onContinue: () {
          HapticFeedback.selectionClick();
          Navigator.of(context).pop();
        },
      ),
    );
  }

  void _showSummary() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            HistorySummaryScreen(data: _data!, chapterScores: _chapterScores),
      ),
    );
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _messages.isEmpty) return;
      final BuildContext? messageContext = _messages.last.key.currentContext;
      if (messageContext != null) {
        Scrollable.ensureVisible(
          messageContext,
          alignment: 0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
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
      return const Scaffold(
        body: Center(child: CupertinoActivityIndicator(radius: 16)),
      );
    }
    if (_data == null) {
      return const Scaffold(
        body: Center(child: Text('Unable to load history.')),
      );
    }
    if (_data!.chapters.isEmpty ||
        _data!.chapters.any(
          (HistoryChapter chapter) => chapter.questions.isEmpty,
        )) {
      return const Scaffold(
        body: Center(child: Text('History content is not ready yet.')),
      );
    }
    final HistoryQuestion? question = _showChoices
        ? _data!.chapters[_chapterIndex].questions[_questionIndex]
        : null;
    final bool showAdvanceButton = _isIntroStage || _isNarrationStage;
    final int currentGuideIndex = _messages.lastIndexWhere(
      (_ChatMessage message) => !message.isPlayer && !message.isLabel,
    );
    return PopScope(
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          _routeActive = false;
          _stopPassage();
        }
      },
      child: Scaffold(
        appBar: AppHeader(title: _data!.title),
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (int index = 0; index < _messages.length; index++)
                        _MessageBubble(
                          key: _messages[index].key,
                          message: _messages[index],
                          isCurrentGuide: index == currentGuideIndex,
                          reaction:
                              index == currentGuideIndex &&
                                  _revealedChoice != null
                              ? (_revealCorrect
                                    ? _AvatarReaction.correct
                                    : _AvatarReaction.incorrect)
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (Widget child, Animation<double> animation) {
                  final Animation<Offset> offset = Tween<Offset>(
                    begin: const Offset(0, 0.06),
                    end: Offset.zero,
                  ).animate(animation);
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(position: offset, child: child),
                  );
                },
                child: question == null
                    ? const SizedBox.shrink(key: ValueKey<String>('no-choices'))
                    : SafeArea(
                        key: ValueKey<String>('$_chapterIndex-$_questionIndex'),
                        top: false,
                        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            for (final QuestionChoice choice
                                in question.choices) ...<Widget>[
                              AnswerOptionButton(
                                label: choice.text,
                                state: _answerStateFor(choice),
                                onTap: () => _answer(choice),
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
              ),
              if (_currentPassage?.speak == true)
                ListenableBuilder(
                  listenable: _narration,
                  builder: (BuildContext context, Widget? child) => Column(
                    children: <Widget>[
                      TextButton.icon(
                        style: const ButtonStyle(enableFeedback: false),
                        onPressed: SoundService.instance.wrapTap(
                          !SettingsService.instance.narrationEnabled
                              ? null
                              : () {
                                  if (_narration.isPlaying) {
                                    _narration.stop();
                                  } else if (_screenActive) {
                                    _narration.play(_currentPassage!.text);
                                  }
                                },
                        ),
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
                      if (_narration.isUnavailable)
                        const Text('Narration unavailable on this device.'),
                    ],
                  ),
                ),
              if (showAdvanceButton)
                SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: PrimaryButton(
                    label: _advanceButtonLabel(),
                    icon: Icons.arrow_forward_rounded,
                    onPressed: _pendingGuideMessages > 0
                        ? null
                        : _isIntroStage
                        ? _showNextIntro
                        : _showNextNarration,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  AnswerOptionState _answerStateFor(QuestionChoice choice) {
    if (_revealedChoice?.id != choice.id) return AnswerOptionState.defaultState;
    return _revealCorrect
        ? AnswerOptionState.correct
        : AnswerOptionState.incorrect;
  }

  String _advanceButtonLabel() {
    if (_isIntroStage) {
      final bool isLast = _introIndex + 1 >= _data!.introduction.length;
      return isLast ? 'START CHAPTER 1' : 'NEXT';
    }
    final bool isLastNarration =
        _narrationIndex + 1 >= _data!.chapters[_chapterIndex].narration.length;
    return isLastNarration ? 'START CHAPTER QUIZ' : 'NEXT';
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
    final int score = chapterScores.fold<int>(
      0,
      (int sum, int chapterScore) => sum + chapterScore,
    );
    return Scaffold(
      appBar: const AppHeader(title: 'Story Complete'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: <Widget>[
                    Icon(
                      Icons.auto_stories_rounded,
                      size: 44,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '$score / $total',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 4),
                    const Text('Questions answered correctly'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            for (int index = 0; index < data.chapters.length; index++)
              ListTile(
                leading: Icon(
                  Icons.bookmark_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(data.chapters[index].title),
                trailing: Text(
                  '${chapterScores[index]} / ${data.chapters[index].questions.length}',
                ),
              ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'HOME',
              icon: Icons.home_rounded,
              onPressed: () =>
                  Navigator.of(context).pushReplacementNamed('/home'),
            ),
          ],
        ),
      ),
    );
  }
}

enum _AvatarReaction { correct, incorrect }

class _ChatMessage {
  _ChatMessage({
    required this.text,
    this.guideName = '',
    this.isPlayer = false,
    this.isLabel = false,
    this.typingCompleter,
  });

  final String text;
  final String guideName;
  final bool isPlayer;
  final bool isLabel;
  final Completer<void>? typingCompleter;
  final GlobalKey key = GlobalKey();
}

class _MessageBubble extends StatefulWidget {
  const _MessageBubble({
    super.key,
    required this.message,
    required this.isCurrentGuide,
    this.reaction,
  });

  final _ChatMessage message;
  final bool isCurrentGuide;
  final _AvatarReaction? reaction;

  @override
  State<_MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<_MessageBubble> {
  late final ValueNotifier<bool> _isSpeaking;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _isSpeaking = ValueNotifier<bool>(
      !widget.message.isPlayer && !widget.message.isLabel,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    final _ChatMessage message = widget.message;
    if (message.isLabel) {
      return _entryTransition(
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              message.text,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(color: tokens.primary),
            ),
          ),
        ),
      );
    }
    if (message.isPlayer) {
      return _entryTransition(
        Align(
          alignment: Alignment.centerRight,
          child: _messageContainer(context, tokens, isPlayer: true),
        ),
      );
    }
    return _entryTransition(
      Align(
        alignment: Alignment.centerLeft,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double maxBubbleWidth = (constraints.maxWidth - 66)
                .clamp(0.0, constraints.maxWidth)
                .toDouble();
            return Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _StoryNarratorAvatar(
                  isSpeaking: _isSpeaking,
                  isCurrent: widget.isCurrentGuide,
                  reaction: widget.reaction,
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxBubbleWidth),
                  child: _messageContainer(context, tokens, isPlayer: false),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _messageContainer(
    BuildContext context,
    AppThemeTokens tokens, {
    required bool isPlayer,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: isPlayer ? tokens.primary : tokens.paper,
      borderRadius: BorderRadius.circular(AppRadius.control),
      border: isPlayer ? null : Border.all(color: tokens.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (!isPlayer)
          Text(
            widget.message.guideName,
            style: TextStyle(
              color: tokens.gold,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        _TypewriterText(
          text: widget.message.text,
          enabled: !isPlayer,
          onFinished: widget.message.typingCompleter == null
              ? null
              : _completeTyping,
          style: TextStyle(color: isPlayer ? Colors.white : tokens.ink),
        ),
      ],
    ),
  );

  void _completeTyping() {
    if (!_disposed) _isSpeaking.value = false;
    final Completer<void>? completer = widget.message.typingCompleter;
    if (completer != null && !completer.isCompleted) completer.complete();
  }

  @override
  void dispose() {
    _disposed = true;
    final Completer<void>? completer = widget.message.typingCompleter;
    if (completer != null && !completer.isCompleted) completer.complete();
    _isSpeaking.dispose();
    super.dispose();
  }

  Widget _entryTransition(Widget child) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 240),
    curve: Curves.easeOutCubic,
    builder: (BuildContext context, double progress, Widget? child) => Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, (1 - progress) * 8),
        child: child,
      ),
    ),
    child: child,
  );
}

class _StoryNarratorAvatar extends StatefulWidget {
  const _StoryNarratorAvatar({
    required this.isSpeaking,
    required this.isCurrent,
    this.reaction,
  });

  final ValueListenable<bool> isSpeaking;
  final bool isCurrent;
  final _AvatarReaction? reaction;

  @override
  State<_StoryNarratorAvatar> createState() => _StoryNarratorAvatarState();
}

class _StoryNarratorAvatarState extends State<_StoryNarratorAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motionController;
  bool _reactionInProgress = false;
  bool _animationsDisabled = false;

  @override
  void initState() {
    super.initState();
    _motionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..addStatusListener(_onMotionStatus);
    widget.isSpeaking.addListener(_updateMotion);
    _updateMotion();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled != _animationsDisabled) {
      _animationsDisabled = disabled;
      _updateMotion();
    }
  }

  @override
  void didUpdateWidget(covariant _StoryNarratorAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSpeaking != widget.isSpeaking) {
      oldWidget.isSpeaking.removeListener(_updateMotion);
      widget.isSpeaking.addListener(_updateMotion);
    }
    if (widget.isCurrent &&
        widget.reaction != null &&
        widget.reaction != oldWidget.reaction &&
        !_animationsDisabled) {
      _reactionInProgress = true;
      _motionController.duration = const Duration(milliseconds: 500);
      _motionController.forward(from: 0);
    } else if (oldWidget.isCurrent != widget.isCurrent ||
        oldWidget.isSpeaking != widget.isSpeaking ||
        oldWidget.reaction != widget.reaction) {
      if (widget.reaction == null || !widget.isCurrent) {
        _reactionInProgress = false;
      }
      _updateMotion();
    }
  }

  void _onMotionStatus(AnimationStatus status) {
    if (_reactionInProgress && status == AnimationStatus.completed) {
      _reactionInProgress = false;
      _updateMotion();
    }
  }

  void _updateMotion() {
    if (!widget.isCurrent || _animationsDisabled) {
      _reactionInProgress = false;
      _motionController.stop();
      _motionController.value = 0;
    } else if (!_reactionInProgress) {
      _motionController.duration = widget.isSpeaking.value
          ? const Duration(milliseconds: 340)
          : const Duration(milliseconds: 1200);
      _motionController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    widget.isSpeaking.removeListener(_updateMotion);
    _motionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    return ValueListenableBuilder<bool>(
      valueListenable: widget.isSpeaking,
      builder: (BuildContext context, bool isSpeaking, Widget? child) =>
          AnimatedBuilder(
            animation: _motionController,
            builder: (BuildContext context, Widget? child) {
              final double progress = _motionController.value;
              final double motion = Curves.easeInOut.transform(progress);
              final bool reacting = _reactionInProgress;
              final bool correct = widget.reaction == _AvatarReaction.correct;
              final double bounce = reacting && correct
                  ? math.sin(progress * math.pi)
                  : 0;
              final double tilt = reacting && !correct
                  ? math.sin(progress * math.pi * 2) * 0.13
                  : 0;
              final double bob = reacting ? 0 : motion * (isSpeaking ? 2 : 1);
              final double scale = reacting
                  ? 1 + bounce * 0.16
                  : 1 + motion * (isSpeaking ? 0.16 : 0.035);
              return SizedBox(
                width: 58,
                height: 58,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Transform.translate(
                      offset: Offset(0, -bob - bounce * 5),
                      child: Transform.rotate(
                        angle: tilt,
                        child: Transform.scale(
                          scale: scale,
                          child: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: tokens.primary.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.record_voice_over_rounded,
                              color: Color.lerp(
                                tokens.primary,
                                tokens.gold,
                                motion,
                              ),
                              size: 32,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (widget.isCurrent && widget.reaction != null)
                      Positioned(
                        top: 1,
                        right: 0,
                        child: Semantics(
                          label: correct ? 'Correct answer' : 'Keep trying',
                          child: Container(
                            width: 21,
                            height: 21,
                            decoration: BoxDecoration(
                              color: correct ? tokens.success : tokens.gold,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              correct
                                  ? Icons.sentiment_very_satisfied_rounded
                                  : Icons.favorite_rounded,
                              color: Colors.white,
                              size: 15,
                            ),
                          ),
                        ),
                      )
                    else if (widget.isCurrent && isSpeaking)
                      Positioned(
                        top: 1,
                        right: 0,
                        child: Opacity(
                          opacity: 0.7 + motion * 0.3,
                          child: Transform.scale(
                            scale: 0.85 + motion * 0.2,
                            child: Container(
                              width: 19,
                              height: 19,
                              decoration: BoxDecoration(
                                color: tokens.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.graphic_eq_rounded,
                                color: Colors.white,
                                size: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
    );
  }
}

class _TypewriterText extends StatefulWidget {
  const _TypewriterText({
    required this.text,
    required this.style,
    required this.enabled,
    this.onFinished,
  });

  final String text;
  final TextStyle style;
  final bool enabled;
  final VoidCallback? onFinished;

  @override
  State<_TypewriterText> createState() => _TypewriterTextState();
}

class _TypewriterTextState extends State<_TypewriterText> {
  Timer? _timer;
  int _visibleCharacters = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) {
      _visibleCharacters = widget.text.length;
      return;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 12), (Timer timer) {
      if (_visibleCharacters >= widget.text.length) {
        timer.cancel();
        _notifyFinished();
        return;
      }
      if (mounted) {
        setState(() => _visibleCharacters++);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _notifyFinished();
    super.dispose();
  }

  void _notifyFinished() {
    if (_finished) return;
    _finished = true;
    widget.onFinished?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      widget.text.substring(0, _visibleCharacters),
      style: widget.style,
    );
  }
}
