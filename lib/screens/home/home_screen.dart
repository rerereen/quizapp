import 'package:flutter/material.dart';
import '../../services/sound_service.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/common/common.dart';
import '../settings/settings_screen.dart';
import '../stats/stats_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const String routeName = '/home';

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  IconButton(
                    enableFeedback: false,
                    tooltip: 'Stats',
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    onPressed: SoundService.instance.wrapTap(
                      () => Navigator.of(context).pushNamed(StatsScreen.routeName),
                    ),
                    icon: const Icon(Icons.bar_chart_rounded),
                  ),
                  IconButton(
                    enableFeedback: false,
                    tooltip: 'Settings',
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    onPressed: SoundService.instance.wrapTap(
                      () => Navigator.of(context).pushNamed(SettingsScreen.routeName),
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
                    const Icon(Icons.bolt_rounded, color: Colors.white, size: 42),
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
                onPressed: () =>
                    Navigator.of(context).pushNamed('/villasis-history'),
              ),
              const SizedBox(height: 12),
              OutlineButton(
                label: 'CASUAL MODE',
                icon: Icons.menu_book_rounded,
                onPressed: () => Navigator.of(context).pushNamed('/casual'),
              ),
              const SizedBox(height: 12),
              OutlineButton(
                label: 'SURVIVAL MODE',
                icon: Icons.shield_rounded,
                onPressed: () => Navigator.of(context).pushNamed('/survival'),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

