import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/history_progress_service.dart';
import '../../services/settings_service.dart';
import '../../services/sound_service.dart';
import '../../widgets/common/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const String routeName = '/settings';

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String message,
  ) async {
    final bool? result = await showCupertinoDialog<bool>(
      context: context,
      builder: (BuildContext context) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: SoundService.instance.wrapTap(
              () => Navigator.of(context).pop(false),
            ),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: SoundService.instance.wrapTap(
              () => Navigator.of(context).pop(true),
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _resetHistoryProgress(BuildContext context) async {
    final bool confirmed = await _confirm(
      context,
      'Reset History Progress?',
      'This clears your saved chapter and unlocked chapters, and restarts the history quiz from the introduction.',
    );
    if (!confirmed) return;
    await HistoryProgress.clear(kVillasisHistoryStoryId);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('History progress reset.')));
    }
  }

  Future<void> _clearAppData(BuildContext context) async {
    final bool confirmed = await _confirm(
      context,
      'Clear App Data?',
      'This erases all saved progress, stats and settings, and cannot be undone.',
    );
    if (!confirmed) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    SettingsService.instance.resetToDefaults();
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('All app data cleared.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(title: 'Settings'),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: SettingsService.instance,
          builder: (BuildContext context, Widget? child) {
            final SettingsService settings = SettingsService.instance;
            return ListView(
              padding: const EdgeInsets.all(20),
              children: <Widget>[
                const _SectionHeader('Appearance'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListRow(
                      leadingIcon: Icons.dark_mode_rounded,
                      title: 'Dark Mode',
                      trailing: AppSwitch(
                        value: settings.darkMode,
                        onChanged: settings.setDarkMode,
                        semanticLabel: 'Dark mode',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Row(
                          children: <Widget>[
                            Icon(Icons.text_fields_rounded),
                            SizedBox(width: 12),
                            Text('Text Size'),
                          ],
                        ),
                        const SizedBox(height: 12),
                        AppSegmentedControl<AppTextSize>(
                          groupValue: settings.textSize,
                          children: <AppTextSize, Widget>{
                            for (final AppTextSize size in AppTextSize.values)
                              size: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                child: Text(size.label),
                              ),
                          },
                          onValueChanged: settings.setTextSize,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const _SectionHeader('Sound'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListRow(
                      leadingIcon: Icons.record_voice_over_rounded,
                      title: 'Story Mode Narration',
                      trailing: AppSwitch(
                        value: settings.narrationEnabled,
                        onChanged: settings.setNarrationEnabled,
                        semanticLabel: 'Story mode narration',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Icon(Icons.volume_up_rounded),
                            const SizedBox(width: 12),
                            const Text('Narration Volume'),
                            const Spacer(),
                            Text(
                              '${(settings.narrationVolume * 100).round()}%',
                            ),
                          ],
                        ),
                        Semantics(
                          label: 'Narration volume',
                          child: Slider(
                            value: settings.narrationVolume,
                            onChanged: settings.setNarrationVolume,
                            semanticFormatterCallback: (double value) =>
                                '${(value * 100).round()} percent',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListRow(
                      leadingIcon: Icons.volume_up_rounded,
                      title: 'Sound Effects',
                      subtitle:
                          'System sounds use device volume and vary by platform',
                      trailing: AppSwitch(
                        value: settings.soundEnabled,
                        onChanged: settings.setSoundEnabled,
                        semanticLabel: 'Sound effects',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const _SectionHeader('Gameplay'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListRow(
                      leadingIcon: Icons.favorite_rounded,
                      title: 'Lives System (Temporary)',
                      subtitle: 'Three mistakes restart the current level',
                      trailing: AppSwitch(
                        value: settings.livesEnabled,
                        onChanged: settings.setLivesEnabled,
                        semanticLabel: 'Lives system',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const _SectionHeader('Data'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListRow(
                      leadingIcon: Icons.restart_alt_rounded,
                      title: 'Reset History Progress',
                      subtitle:
                          'Restart the Villasis history quiz from the beginning',
                      onTap: () => _resetHistoryProgress(context),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListRow(
                      leadingIcon: Icons.delete_forever_rounded,
                      title: 'Clear App Data',
                      subtitle: 'Erase all progress, stats and settings',
                      onTap: () => _clearAppData(context),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}
