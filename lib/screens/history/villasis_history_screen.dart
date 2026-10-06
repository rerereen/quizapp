import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/history_quiz_models.dart';
import '../../services/history_progress_service.dart';
import '../../services/history_quiz_data_service.dart';
import '../../services/sound_service.dart';
import '../../services/stats_service.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/common/common.dart';

class VillasisHistoryScreen extends StatefulWidget {
  const VillasisHistoryScreen({
    super.key,
    this.assetPath = 'assets/data/villasis_history.json',
  });

  static const String routeName = '/villasis-history';
  final String assetPath;

  @override
  State<VillasisHistoryScreen> createState() => _VillasisHistoryScreenState();
}

class _VillasisHistoryScreenState extends State<VillasisHistoryScreen> {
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

  @override
  void initState() {
    super.initState();
    _loadStory();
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
      final HistoryProgress? saved = await HistoryProgress.load(data.id);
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
      await _addGuideMessage(chapter.narration[_narrationIndex]);
    } else {
      await _askCurrentQuestion();
    }
  }

  Future<void> _playIntroduction() async {
    setState(() {
      _isIntroStage = true;
      _introIndex = 0;
    });
    await _addGuideMessage(_data!.introduction.first);
  }

  Future<void> _showNextIntro() async {
    if (!_isIntroStage) return;
    HapticFeedback.selectionClick();
    final List<String> introduction = _data!.introduction;
    if (_introIndex + 1 < introduction.length) {
      setState(() => _introIndex++);
      await _addGuideMessage(introduction[_introIndex]);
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
    await _addGuideMessage(chapter.narration.first);
  }

  Future<void> _showNextNarration() async {
    if (!_isNarrationStage) {
      return;
    }
    HapticFeedback.selectionClick();
    final HistoryChapter chapter = _data!.chapters[_chapterIndex];
    if (_narrationIndex + 1 < chapter.narration.length) {
      setState(() => _narrationIndex++);
      await _saveProgress();
      await _addGuideMessage(chapter.narration[_narrationIndex]);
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
    await _addGuideMessage(question.prompt);
    if (mounted) setState(() => _showChoices = true);
  }

  Future<void> _addGuideMessage(String text, {bool isLabel = false}) async {
    if (!mounted) return;
    setState(() => _pendingGuideMessages++);
    final Future<void> queuedMessage = _guideMessageQueue.then(
      (_) => _displayGuideMessage(text, isLabel: isLabel),
    );
    _guideMessageQueue = queuedMessage;
    try {
      await queuedMessage;
    } finally {
      _pendingGuideMessages--;
      if (mounted) setState(() {});
    }
  }

  Future<void> _displayGuideMessage(String text, {bool isLabel = false}) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    final Completer<void>? typingCompleter = isLabel ? null : Completer<void>();
    setState(
      () => _messages.add(
        _ChatMessage(
          text: text,
          guideName: _data?.guideName ?? '',
          isLabel: isLabel,
          typingCompleter: typingCompleter,
        ),
      ),
    );
    _scrollToLatest();
    if (typingCompleter != null) await typingCompleter.future;
  }

  Future<void> _saveProgress() async {
    if (_data == null) return;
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
    await _addGuideMessage(
      isCorrect ? question.feedbackCorrect : question.feedbackIncorrect,
    );
    if (!mounted) return;
    if (_questionIndex + 1 < _data!.chapters[_chapterIndex].questions.length) {
      setState(() => _questionIndex++);
      await _saveProgress();
      await _askCurrentQuestion();
      return;
    }
    await _celebrateChapterComplete();
    if (!mounted) return;
    if (_chapterIndex + 1 < _data!.chapters.length) {
      setState(() {
        _chapterIndex++;
        _questionIndex = 0;
        _messages.clear();
      });
      await _playChapter();
    } else {
      await HistoryProgress.clear(_data!.id);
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
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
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
    return Scaffold(
      appBar: AppHeader(title: _data!.title),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: _messages.length,
                itemBuilder: (_, int index) => _MessageBubble(
                  key: ValueKey<int>(index),
                  message: _messages[index],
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

class _ChatMessage {
  const _ChatMessage({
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
}

class _MessageBubble extends StatefulWidget {
  const _MessageBubble({super.key, required this.message});

  final _ChatMessage message;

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
                _StoryNarratorAvatar(isSpeaking: _isSpeaking),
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
  const _StoryNarratorAvatar({required this.isSpeaking});

  final ValueListenable<bool> isSpeaking;

  @override
  State<_StoryNarratorAvatar> createState() => _StoryNarratorAvatarState();
}

class _StoryNarratorAvatarState extends State<_StoryNarratorAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motionController;

  @override
  void initState() {
    super.initState();
    _motionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    widget.isSpeaking.addListener(_updateMotion);
    _updateMotion();
  }

  @override
  void didUpdateWidget(covariant _StoryNarratorAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSpeaking != widget.isSpeaking) {
      oldWidget.isSpeaking.removeListener(_updateMotion);
      widget.isSpeaking.addListener(_updateMotion);
      _updateMotion();
    }
  }

  void _updateMotion() {
    if (widget.isSpeaking.value) {
      _motionController.repeat(reverse: true);
    } else {
      _motionController.stop();
      _motionController.value = 0;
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
              final double motion = isSpeaking
                  ? Curves.easeInOut.transform(_motionController.value)
                  : 0;
              return SizedBox(
                width: 58,
                height: 58,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Transform.translate(
                      offset: Offset(0, -2 * motion),
                      child: Transform.scale(
                        scale: 1 + motion * 0.16,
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
                    if (isSpeaking)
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
