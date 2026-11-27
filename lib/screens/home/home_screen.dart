import 'package:flutter/material.dart';
import '../../models/history_quiz_models.dart';
import '../../services/history_progress_service.dart';
import '../../services/history_quiz_data_service.dart';
import '../../services/sound_service.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/common/common.dart';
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
  late Future<(VillasisHistoryData, int)> _chapters;

  @override
  void initState() {
    super.initState();
    _chapters = _loadChapters();
  }

  Future<(VillasisHistoryData, int)> _loadChapters() async {
    final VillasisHistoryData data = await const HistoryQuizDataService().load(
      'assets/data/villasis_history.json',
    );
    return (data, await HistoryProgress.completedChapters(data.id));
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
        _chapters = _loadChapters();
      });
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).pushNamed(SettingsScreen.routeName);
    if (mounted) {
      setState(() {
        _chapters = _loadChapters();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) =>
              SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 40).clamp(
                      0,
                      double.infinity,
                    ),
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            IconButton(
                              enableFeedback: false,
                              tooltip: 'Stats',
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              onPressed: SoundService.instance.wrapTap(
                                () => Navigator.of(
                                  context,
                                ).pushNamed(StatsScreen.routeName),
                              ),
                              icon: const Icon(Icons.bar_chart_rounded),
                            ),
                            IconButton(
                              enableFeedback: false,
                              tooltip: 'Settings',
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              onPressed: SoundService.instance.wrapTap(
                                _openSettings,
                              ),
                              icon: const Icon(Icons.settings_rounded),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: tokens.primary,
                            borderRadius: BorderRadius.circular(AppRadius.card),
                          ),
                          child: Column(
                            children: <Widget>[
                              const Icon(
                                Icons.bolt_rounded,
                                color: Colors.white,
                                size: 42,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'HISTORY OF VILLASIS',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.displaySmall
                                    ?.copyWith(color: Colors.white),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'A chat-guided journey through Villasis, Pangasinan.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        PrimaryButton(
                          label: 'START HISTORY',
                          icon: Icons.auto_stories_rounded,
                          onPressed: _openStory,
                        ),
                        const SizedBox(height: 12),
                        FutureBuilder<(VillasisHistoryData, int)>(
                          future: _chapters,
                          builder: (BuildContext context, snapshot) {
                            if (snapshot.hasError) {
                              return const Text('Unable to load chapters.');
                            }
                            if (!snapshot.hasData) {
                              return const LinearProgressIndicator();
                            }
                            final (data, completed) = snapshot.requireData;
                            return SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: <Widget>[
                                  for (
                                    int index = 0;
                                    index < data.chapters.length;
                                    index++
                                  )
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: OutlinedButton.icon(
                                        onPressed: index <= completed
                                            ? () => _openStory(
                                                chapterIndex: index,
                                              )
                                            : null,
                                        icon: Icon(
                                          index <= completed
                                              ? Icons.book_outlined
                                              : Icons.lock_outline,
                                          size: 16,
                                        ),
                                        label: Text('Chapter ${index + 1}'),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        OutlineButton(
                          label: 'CASUAL MODE',
                          icon: Icons.menu_book_rounded,
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/casual'),
                        ),
                        const SizedBox(height: 12),
                        OutlineButton(
                          label: 'SURVIVAL MODE',
                          icon: Icons.shield_rounded,
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/survival'),
                        ),
                        const Spacer(),
                      ],
                    ),
                  ),
                ),
              ),
        ),
      ),
    );
  }
}
