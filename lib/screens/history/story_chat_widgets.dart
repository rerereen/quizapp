import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/sound_service.dart';
import '../../theme/app_tokens.dart';

const String kLibraryBackgroundAsset = 'assets/images/librar_bg.jpg';
const String kLibrarianPortraitAsset = 'assets/images/librarian_icon.png';

enum LibrarianReaction { none, correct, incorrect, finale }

enum StoryMessageKind { librarian, player, label }

class StoryBackdrop extends StatelessWidget {
  const StoryBackdrop({super.key, required this.child, this.dark = false});

  final Widget child;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Image.asset(kLibraryBackgroundAsset, fit: BoxFit.cover),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: dark
                  ? <Color>[
                      const Color(0xB814100C),
                      const Color(0xA91A130D),
                      const Color(0xCC120E0A),
                    ]
                  : <Color>[
                      const Color(0x9918100A),
                      const Color(0x661A130D),
                      const Color(0xB3120E0A),
                    ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class LibrarianPortrait extends StatefulWidget {
  const LibrarianPortrait({
    super.key,
    this.size = 58,
    this.reaction = LibrarianReaction.none,
    this.reactionKey = 0,
    this.glow = false,
  });

  final double size;
  final LibrarianReaction reaction;
  final int reactionKey;
  final bool glow;

  @override
  State<LibrarianPortrait> createState() => _LibrarianPortraitState();
}

class _LibrarianPortraitState extends State<LibrarianPortrait>
    with TickerProviderStateMixin {
  late final AnimationController _idleController;
  late final AnimationController _reactionController;
  bool _animationsDisabled = false;

  @override
  void initState() {
    super.initState();
    _idleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _reactionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    if (widget.reaction != LibrarianReaction.none) {
      _reactionController.forward();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animationsDisabled = MediaQuery.disableAnimationsOf(context);
    if (_animationsDisabled) {
      _reactionController.stop();
      _reactionController.value = 0;
    }
  }

  @override
  void didUpdateWidget(covariant LibrarianPortrait oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reactionKey != oldWidget.reactionKey &&
        widget.reaction != LibrarianReaction.none &&
        !_animationsDisabled) {
      _reactionController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _idleController.dispose();
    _reactionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double size = widget.size;
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        _idleController,
        _reactionController,
      ]),
      builder: (BuildContext context, Widget? child) {
        final double idle = _animationsDisabled ? 0 : _idleController.value;
        final double reaction = _animationsDisabled
            ? 0
            : _reactionController.value;
        final double flash = math.sin(reaction * math.pi);
        final Color reactionColor = switch (widget.reaction) {
          LibrarianReaction.correct => const Color(0xFF63A96C),
          LibrarianReaction.incorrect => const Color(0xFFD86658),
          LibrarianReaction.finale => const Color(0xFFD7AE58),
          LibrarianReaction.none => Colors.transparent,
        };
        final double bob = math.sin(idle * math.pi) * size * 0.035;
        final double idleTilt = math.sin(idle * math.pi * 2) * 0.035;
        final double shake = widget.reaction == LibrarianReaction.incorrect
            ? math.sin(reaction * math.pi * 8) * (1 - reaction) * 0.12
            : 0;
        final double feedbackBob = widget.reaction == LibrarianReaction.correct
            ? flash * size * 0.055
            : 0;
        final Color? glowColor = widget.glow
            ? const Color(0xFFD7AE58).withValues(alpha: 0.58)
            : widget.reaction == LibrarianReaction.none
            ? null
            : reactionColor.withValues(alpha: flash * 0.78);

        return Semantics(
          image: true,
          label: 'Female Librarian',
          child: Transform.translate(
            offset: Offset(0, -bob - feedbackBob),
            child: Transform.rotate(
              angle: idleTilt + shake,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFE2C17D),
                    width: math.max(1.5, size * 0.025),
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: glowColor ?? Colors.black.withValues(alpha: 0.3),
                      blurRadius: glowColor == null ? size * 0.13 : size * 0.3,
                      spreadRadius: glowColor == null ? 0 : size * 0.025,
                      offset: Offset(0, size * 0.06),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: ColorFiltered(
                    colorFilter: ColorFilter.mode(
                      reactionColor.withValues(
                        alpha: widget.reaction == LibrarianReaction.none
                            ? 0
                            : flash * 0.38,
                      ),
                      BlendMode.srcATop,
                    ),
                    child: Image.asset(
                      kLibrarianPortraitAsset,
                      key: const ValueKey<String>('librarian-portrait'),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class StoryProgressPanel extends StatelessWidget {
  const StoryProgressPanel({
    super.key,
    required this.level,
    required this.levelCount,
    required this.question,
    required this.questionCount,
    required this.score,
    required this.progress,
    required this.showLives,
    required this.livesRemaining,
  });

  final int level;
  final int levelCount;
  final int question;
  final int questionCount;
  final int score;
  final double progress;
  final bool showLives;
  final int livesRemaining;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xF9FFF8E9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2C17D), width: 1.2),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'LEVEL $level OF $levelCount',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: tokens.primary,
                    fontSize: 10,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: tokens.gold.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  'SCORE $score',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: tokens.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'QUESTION $question OF $questionCount',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: tokens.ink.withValues(alpha: 0.72),
                  fontSize: 11,
                  letterSpacing: 0.5,
                ),
              ),
              if (showLives)
                Semantics(
                  label: 'Lives: $livesRemaining of 3',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List<Widget>.generate(
                      3,
                      (int index) => Padding(
                        padding: EdgeInsets.only(right: index == 2 ? 0 : 4),
                        child: Icon(
                          index < livesRemaining
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 17,
                          color: index < livesRemaining
                              ? const Color(0xFFB3433B)
                              : const Color(0xFFB8AA96),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: <Widget>[
                  const ColoredBox(color: Color(0xFFE9DDC7)),
                  AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.centerLeft,
                    widthFactor: progress.clamp(0.0, 1.0).toDouble(),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[Color(0xFF8A5D34), Color(0xFFC29A59)],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StoryMessageBubble extends StatelessWidget {
  const StoryMessageBubble({
    super.key,
    required this.text,
    required this.kind,
    this.guideName = 'Female Librarian',
    this.reaction = LibrarianReaction.none,
    this.reactionKey = 0,
  });

  final String text;
  final StoryMessageKind kind;
  final String guideName;
  final LibrarianReaction reaction;
  final int reactionKey;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    if (kind == StoryMessageKind.label) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xEEDCC9A8),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              text.toUpperCase(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: const Color(0xFF51341F),
                letterSpacing: 1.2,
                fontSize: 11,
              ),
            ),
          ),
        ),
      );
    }

    final bool isPlayer = kind == StoryMessageKind.player;
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: disableAnimations ? 1 : 0, end: 1),
      duration: Duration(milliseconds: disableAnimations ? 0 : 360),
      curve: Curves.easeOutBack,
      builder: (BuildContext context, double value, Widget? child) => Opacity(
        opacity: value.clamp(0.0, 1.0).toDouble(),
        child: Transform.scale(
          scale: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 10),
            child: child,
          ),
        ),
      ),
      child: Align(
        alignment: isPlayer ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width > 650 ? 570 : 330,
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (!isPlayer) ...<Widget>[
                  LibrarianPortrait(
                    size: 52,
                    reaction: reaction,
                    reactionKey: reactionKey,
                  ),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 17,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: isPlayer
                          ? const Color(0xFF69442A)
                          : const Color(0xF9FFF8E9),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(19),
                        topRight: const Radius.circular(19),
                        bottomLeft: Radius.circular(isPlayer ? 19 : 5),
                        bottomRight: Radius.circular(isPlayer ? 5 : 19),
                      ),
                      border: Border.all(
                        color: isPlayer
                            ? const Color(0xFFC29A59)
                            : const Color(0xFFE2C17D),
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (!isPlayer)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              guideName,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: tokens.gold,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                            ),
                          ),
                        Text(
                          text,
                          style: TextStyle(
                            color: isPlayer
                                ? Colors.white
                                : const Color(0xFF342619),
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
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

class StoryWoodButton extends StatefulWidget {
  const StoryWoodButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.soundOnTap = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool soundOnTap;

  @override
  State<StoryWoodButton> createState() => _StoryWoodButtonState();
}

class _StoryWoodButtonState extends State<StoryWoodButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onPressed != null;
    return AnimatedScale(
      scale: _pressed ? 0.975 : 1,
      duration: const Duration(milliseconds: 110),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          enableFeedback: false,
          onHighlightChanged: (bool value) => setState(() => _pressed = value),
          onTap: enabled
              ? widget.soundOnTap
                    ? SoundService.instance.wrapTap(widget.onPressed)
                    : widget.onPressed
              : null,
          child: Ink(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: enabled
                    ? const <Color>[
                        Color(0xFF91623C),
                        Color(0xFF684326),
                        Color(0xFF4F321F),
                      ]
                    : const <Color>[Color(0xFF78634F), Color(0xFF5C4938)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFDDB76C), width: 1.5),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: _pressed ? 7 : 16,
                  offset: Offset(0, _pressed ? 2 : 7),
                ),
                BoxShadow(
                  color: const Color(0xFFF0D18B).withValues(alpha: 0.16),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (widget.icon != null) ...<Widget>[
                  Icon(widget.icon, color: const Color(0xFFFFE6A6), size: 21),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: const Color(0xFFFFF3D0),
                      fontSize: 15,
                      letterSpacing: 1.15,
                      fontWeight: FontWeight.w800,
                    ),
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
