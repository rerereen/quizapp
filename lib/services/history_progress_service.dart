import 'package:shared_preferences/shared_preferences.dart';

/// Story id used by the Villasis history quiz; matches "id" in villasis_history.json.
const String kVillasisHistoryStoryId = 'villasis_history';

/// Persists and restores chapter/question progress so players can resume
/// their last position instead of restarting the whole story.
class HistoryProgress {
  const HistoryProgress({
    required this.chapterIndex,
    required this.questionIndex,
    required this.narrationIndex,
    required this.isNarrationStage,
    required this.scores,
    this.livesRemaining = 3,
  });

  final int chapterIndex;
  final int questionIndex;
  final int narrationIndex;
  final bool isNarrationStage;
  final List<int> scores;
  final int livesRemaining;

  static String _prefix(String storyId) => 'history_progress_$storyId';

  static Future<void> _preserveCompleted(
    SharedPreferences prefs,
    String storyId,
  ) async {
    final String p = _prefix(storyId);
    final int completed = await completedChapters(storyId);
    if (completed > (prefs.getInt('${p}_completed') ?? 0)) {
      await prefs.setInt('${p}_completed', completed);
    }
  }

  static Future<void> save(String storyId, HistoryProgress progress) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String p = _prefix(storyId);
    await _preserveCompleted(prefs, storyId);
    await prefs.setInt('${p}_chapter', progress.chapterIndex);
    await prefs.setInt('${p}_question', progress.questionIndex);
    await prefs.setInt('${p}_narration', progress.narrationIndex);
    await prefs.setBool('${p}_isNarration', progress.isNarrationStage);
    await prefs.setInt('${p}_lives', progress.livesRemaining);
    await prefs.setStringList(
      '${p}_scores',
      progress.scores.map((int s) => s.toString()).toList(growable: false),
    );
  }

  static Future<HistoryProgress?> load(String storyId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String p = _prefix(storyId);
    final int? chapterIndex = prefs.getInt('${p}_chapter');
    final List<String>? scores = prefs.getStringList('${p}_scores');
    if (chapterIndex == null || scores == null) return null;
    return HistoryProgress(
      chapterIndex: chapterIndex,
      questionIndex: prefs.getInt('${p}_question') ?? 0,
      narrationIndex: prefs.getInt('${p}_narration') ?? 0,
      isNarrationStage: prefs.getBool('${p}_isNarration') ?? true,
      scores: scores.map(int.parse).toList(growable: false),
      livesRemaining: prefs.getInt('${p}_lives') ?? 3,
    );
  }

  static Future<void> clearIfScoreCountDiffers(
    String storyId,
    int expectedChapterCount,
  ) async {
    final HistoryProgress? saved = await load(storyId);
    if (saved != null && saved.scores.length != expectedChapterCount) {
      await clearResume(storyId);
    }
  }

  /// Completed chapters remain unlocked even after the story is finished.
  static Future<int> completedChapters(String storyId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String p = _prefix(storyId);
    final int completed = prefs.getInt('${p}_completed') ?? 0;
    final int currentChapter = prefs.getInt('${p}_chapter') ?? 0;
    return completed > currentChapter ? completed : currentChapter;
  }

  static Future<void> completeChapter(String storyId, int chapterIndex) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final int completed = await completedChapters(storyId);
    if (chapterIndex + 1 > completed) {
      await prefs.setInt('${_prefix(storyId)}_completed', chapterIndex + 1);
    }
  }

  static Future<void> clearResume(String storyId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String p = _prefix(storyId);
    await _preserveCompleted(prefs, storyId);
    await prefs.remove('${p}_chapter');
    await prefs.remove('${p}_question');
    await prefs.remove('${p}_narration');
    await prefs.remove('${p}_isNarration');
    await prefs.remove('${p}_lives');
    await prefs.remove('${p}_scores');
  }

  static Future<void> clear(String storyId) async {
    await clearResume(storyId);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('${_prefix(storyId)}_completed');
  }
}
