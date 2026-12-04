library;

import 'models.dart';

/// Human-like social rhythm tracker replacing rigid round cooldowns.
///
/// - Tracks `recentAiIds` (last 3 AI-sent stickers) & `recentUserIds` (last 2 user-sent stickers)
/// - Maintains `burstCount` (consecutive sticker rounds, resets to 0 on `text_only`)
/// - Maps [StickerFrequency] tiers to confidence thresholds & provides 0ms fast bypass
class StickerSocialTracker {
  final Map<String, List<String>> _recentAiByConv = <String, List<String>>{};
  final Map<String, List<String>> _recentUserByConv =
      <String, List<String>>{};
  final Map<String, int> _burstByConv = <String, int>{};

  List<String> recentAiIds(String conversationId) => List<String>.unmodifiable(
    _recentAiByConv[conversationId] ?? const <String>[],
  );

  List<String> recentUserIds(String conversationId) => List<String>.unmodifiable(
    _recentUserByConv[conversationId] ?? const <String>[],
  );

  int burstCount(String conversationId) => _burstByConv[conversationId] ?? 0;

  void recordUserSticker(String conversationId, String stickerId) {
    final List<String> list = _recentUserByConv.putIfAbsent(
      conversationId,
      () => <String>[],
    );
    list.remove(stickerId);
    list.add(stickerId);
    if (list.length > 2) list.removeAt(0);
  }

  void recordAiSticker(String conversationId, String stickerId) {
    final List<String> list = _recentAiByConv.putIfAbsent(
      conversationId,
      () => <String>[],
    );
    list.remove(stickerId);
    list.add(stickerId);
    if (list.length > 3) list.removeAt(0);
    _burstByConv[conversationId] = (_burstByConv[conversationId] ?? 0) + 1;
  }

  void recordAiTextOnly(String conversationId) {
    _burstByConv[conversationId] = 0;
  }

  void clearConversation(String conversationId) {
    _recentAiByConv.remove(conversationId);
    _recentUserByConv.remove(conversationId);
    _burstByConv.remove(conversationId);
  }

  static double confidenceThreshold(StickerFrequency frequency) {
    switch (frequency) {
      case StickerFrequency.off:
        return 1.01;
      case StickerFrequency.rare:
        return 0.85;
      case StickerFrequency.normal:
        return 0.65;
      case StickerFrequency.active:
        return 0.45;
    }
  }

  /// 0ms rule fast-bypass: skips planner for off/empty/web-search/long technical inputs.
  static bool shouldFastBypass({
    required StickerFrequency frequency,
    required bool hasStickers,
    required bool willWebSearch,
    required bool userSentSticker,
    required String userText,
  }) {
    if (frequency == StickerFrequency.off || !hasStickers) return true;
    if (willWebSearch) return true;
    final String trimmed = userText.trim();
    if (!userSentSticker &&
        (trimmed.length > 160 || trimmed.contains('```'))) {
      return true;
    }
    return false;
  }
}
