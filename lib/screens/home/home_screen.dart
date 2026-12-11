import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/history_quiz_models.dart';
import '../../services/history_progress_service.dart';
import '../../services/history_quiz_data_service.dart';
import '../../services/sound_service.dart';
import '../../services/stats_service.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/common/confirm_leave_dialog.dart';
import '../history/story_chat_widgets.dart';
import '../history/villasis_history_screen.dart';
import '../settings/settings_screen.dart';
import '../stats/stats_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const String routeName = '/home';

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<(VillasisHistoryData, int)> _levels;

  @override
  void initState() {
    super.initState();
    _levels = _loadLevels();
  }

  Future<(VillasisHistoryData, int)> _loadLevels() async {
    final VillasisHistoryData data = await const HistoryQuizDataService().load(
      'assets/data/villasis_history.json',
    );
    await HistoryProgress.clearIfScoreCountDiffers(
      data.id,
      data.chapters.length,
    );
    return (data, await HistoryProgress.completedChapters(data.id));
  }

  bool _confirmingExit = false;

  Future<void> _exitApp() async {
    if (_confirmingExit) return;
    _confirmingExit = true;
    try {
      final bool exit = await confirmLeave(
        context,
        title: 'Exit VillaQuiz?',
        message: 'Are you sure you want to exit the app?',
        leaveLabel: 'Exit',
      );
      if (exit && mounted) await SystemNavigator.pop();
    } finally {
      _confirmingExit = false;
    }
  }

  Future<void> _openStory({int? chapterIndex}) async {
    if (chapterIndex == null) {
      await Navigator.of(context).pushNamed(VillasisHistoryScreen.routeName);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VillasisHistoryScreen(chapterIndex: chapterIndex),
        ),
      );
    }
    if (mounted) {
      setState(() {
        _levels = _loadLevels();
      });
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).pushNamed(SettingsScreen.routeName);
    if (mounted) {
      setState(() {
        _levels = _loadLevels();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _exitApp();
      },
      child: _buildHome(context),
    );
  }

  Widget _buildHome(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    final bool darkMode = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: StoryBackdrop(
        dark: darkMode,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) =>
                SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 10,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 20,
                    ),
                    child: IntrinsicHeight(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  FutureBuilder<QuizStats>(
                                    future: StatsService.instance.load(),
                                    builder:
                                        (
                                          BuildContext context,
                                          AsyncSnapshot<QuizStats> snapshot,
                                        ) {
                                          if (!snapshot.hasData) {
                                            return const SizedBox.shrink();
                                          }
                                          final int knowledgePoints = snapshot
                                              .data!
                                              .totalKnowledgePoints
                                              .round();
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: tokens.gold.withValues(
                                                alpha: 0.16,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    AppRadius.pill,
                                                  ),
                                              border: Border.all(
                                                color: tokens.gold.withValues(
                                                  alpha: 0.65,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                Icon(
                                                  Icons.stars_rounded,
                                                  color: tokens.gold,
                                                  size: 20,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  '$knowledgePoints KP',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleMedium
                                                      ?.copyWith(
                                                        color: darkMode
                                                            ? const Color(
                                                                0xFFFFE6A6,
                                                              )
                                                            : tokens.primary,
                                                        fontSize: 20,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                  ),
                                  Row(
                                    children: <Widget>[
                                      _HomeIconButton(
                                        tooltip: 'Your stats',
                                        icon: Icons.auto_graph_rounded,
                                        onPressed: () => Navigator.of(
                                          context,
                                        ).pushNamed(StatsScreen.routeName),
                                      ),
                                      const SizedBox(width: 8),
                                      _HomeIconButton(
                                        tooltip: 'Settings',
                                        icon: Icons.settings_rounded,
                                        onPressed: _openSettings,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const Spacer(),
                              TweenAnimationBuilder<double>(
                                tween: Tween<double>(begin: 0.88, end: 1),
                                duration: const Duration(milliseconds: 650),
                                curve: Curves.easeOutBack,
                                builder:
                                    (
                                      BuildContext context,
                                      double scale,
                                      Widget? child,
                                    ) => Transform.scale(
                                      scale: scale,
                                      child: child,
                                    ),
                                child: const Center(
                                  child: LibrarianPortrait(size: 126),
                                ),
                              ),
                              const SizedBox(height: 18),
                              TweenAnimationBuilder<double>(
                                tween: Tween<double>(begin: 0, end: 1),
                                duration: const Duration(milliseconds: 700),
                                builder:
                                    (
                                      BuildContext context,
                                      double opacity,
                                      Widget? child,
                                    ) => Opacity(
                                      opacity: opacity,
                                      child: Transform.translate(
                                        offset: Offset(0, (1 - opacity) * 12),
                                        child: child,
                                      ),
                                    ),
                                child: Column(
                                  children: <Widget>[
                                    Text(
                                      'VILLAQUIZ',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(
                                            color: const Color(0xFFFFE6A6),
                                            fontSize: 32,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.1,
                                            shadows: const <Shadow>[
                                              Shadow(
                                                color: Colors.black54,
                                                blurRadius: 16,
                                                offset: Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                    ),
                                    const SizedBox(height: 9),
                                    Text(
                                      'Discover the Story of the Colony of Bees',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontSize: 17,
                                            shadows: const <Shadow>[
                                              Shadow(
                                                color: Colors.black54,
                                                blurRadius: 10,
                                              ),
                                            ],
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              StoryWoodButton(
                                key: const ValueKey<String>('start-history'),
                                label: 'START HISTORY',
                                icon: Icons.auto_stories_rounded,
                                onPressed: _openStory,
                              ),
                              const SizedBox(height: 22),
                              FutureBuilder<(VillasisHistoryData, int)>(
                                future: _levels,
                                builder: (BuildContext context, snapshot) {
                                  if (snapshot.hasError) {
                                    return const Text(
                                      'Unable to load story levels.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Colors.white),
                                    );
                                  }
                                  if (!snapshot.hasData) {
                                    return const Center(
                                      child: SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFFFFE6A6),
                                        ),
                                      ),
                                    );
                                  }
                                  final (data, completed) =
                                      snapshot.requireData;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      Text(
                                        'YOUR HISTORY SHELF',
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(
                                              color: const Color(0xFFFFE6A6),
                                              letterSpacing: 1.4,
                                            ),
                                      ),
                                      const SizedBox(height: 9),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(
                                            alpha: 0.28,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.26,
                                            ),
                                          ),
                                        ),
                                        child: SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          child: Row(
                                            children: <Widget>[
                                              for (
                                                int index = 0;
                                                index < data.chapters.length;
                                                index++
                                              )
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        right: 7,
                                                      ),
                                                  child: OutlinedButton(
                                                    onPressed:
                                                        index <= completed
                                                        ? () => _openStory(
                                                            chapterIndex: index,
                                                          )
                                                        : null,
                                                    style: OutlinedButton.styleFrom(
                                                      foregroundColor:
                                                          const Color(
                                                            0xFFFFE6A6,
                                                          ),
                                                      side: BorderSide(
                                                        color:
                                                            index <= completed
                                                            ? tokens.gold
                                                            : Colors.white24,
                                                      ),
                                                      minimumSize: const Size(
                                                        54,
                                                        42,
                                                      ),
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      'LEVEL ${index + 1}',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: _SecondaryModeButton(
                                      label: 'CASUAL MODE',
                                      icon: Icons.menu_book_rounded,
                                      onPressed: () => Navigator.of(
                                        context,
                                      ).pushNamed('/casual'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _SecondaryModeButton(
                                      label: 'SURVIVAL MODE',
                                      icon: Icons.shield_rounded,
                                      onPressed: () => Navigator.of(
                                        context,
                                      ).pushNamed('/survival'),
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                            ],
                          ),
                        ),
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

class _HomeIconButton extends StatelessWidget {
  const _HomeIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: SoundService.instance.wrapTap(onPressed),
        enableFeedback: false,
        color: const Color(0xFFFFE6A6),
        icon: Icon(icon),
      ),
    );
  }
}

class _SecondaryModeButton extends StatelessWidget {
  const _SecondaryModeButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: SoundService.instance.wrapTap(onPressed),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        enableFeedback: false,
        side: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
        backgroundColor: Colors.black.withValues(alpha: 0.18),
        minimumSize: const Size(44, 48),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      icon: Icon(icon, size: 18),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}
