import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/open_models.dart';

/// 本地文件持久化层（自动适配 Flutter Widget 测试无插件环境）。
class OpenStorage {
  OpenStorage({Directory? overrideDirectory, this.inMemory = false})
      : _overrideDirectory = overrideDirectory;

  final Directory? _overrideDirectory;
  final bool inMemory;
  Directory? _cachedDir;

  Future<Directory?> _resolveDir() async {
    if (inMemory) return null;
    if (_overrideDirectory != null) return _overrideDirectory;
    if (_cachedDir != null) return _cachedDir;
    try {
      final dir = await getApplicationDocumentsDirectory();
      _cachedDir = dir;
      return dir;
    } catch (_) {
      return null;
    }
  }

  Future<File?> _file(String name) async {
    final dir = await _resolveDir();
    if (dir == null) return null;
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$name');
  }

  Future<OpenAppConfig> loadConfig() async {
    final file = await _file('open_config.json');
    if (file == null || !await file.exists()) {
      return OpenAppConfig.defaults();
    }
    try {
      final raw = await file.readAsString();
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return OpenAppConfig.fromJson(map);
    } catch (_) {
      return OpenAppConfig.defaults();
    }
  }

  Future<void> saveConfig(OpenAppConfig config) async {
    final file = await _file('open_config.json');
    if (file == null) return;
    await file.writeAsString(jsonEncode(config.toJson()));
  }

  Future<List<OpenConversation>> loadConversations() async {
    final file = await _file('open_conversations.json');
    if (file == null || !await file.exists()) return const [];
    try {
      final raw = await file.readAsString();
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(OpenConversation.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveConversations(List<OpenConversation> items) async {
    final file = await _file('open_conversations.json');
    if (file == null) return;
    await file.writeAsString(
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<OpenMemoryEntry>> loadMemories() async {
    final file = await _file('open_memories.json');
    if (file == null || !await file.exists()) return const [];
    try {
      final raw = await file.readAsString();
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(OpenMemoryEntry.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveMemories(List<OpenMemoryEntry> entries) async {
    final file = await _file('open_memories.json');
    if (file == null) return;
    await file.writeAsString(
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<OpenStickerItem>> loadStickers() async {
    final file = await _file('open_stickers.json');
    if (file == null || !await file.exists()) {
      return defaultDemoStickers();
    }
    try {
      final raw = await file.readAsString();
      final list = jsonDecode(raw) as List<dynamic>;
      final parsed = list
          .whereType<Map<String, dynamic>>()
          .map(OpenStickerItem.fromJson)
          .toList();
      return parsed.isEmpty ? defaultDemoStickers() : parsed;
    } catch (_) {
      return defaultDemoStickers();
    }
  }

  Future<void> saveStickers(List<OpenStickerItem> items) async {
    final file = await _file('open_stickers.json');
    if (file == null) return;
    await file.writeAsString(
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  /// 预置 4 张原创几何 Demo 表情包，初始 useCount 均为 0。
  static List<OpenStickerItem> defaultDemoStickers() {
    return const [
      OpenStickerItem(
        id: 'demo_happy',
        label: '开心',
        meaning: '轻松愉快、打招呼或表达赞同',
        assetPath: 'assets/demo_stickers/happy.png',
        useCount: 0,
      ),
      OpenStickerItem(
        id: 'demo_question',
        label: '疑惑',
        meaning: '好奇追问、有疑问或想确认细节',
        assetPath: 'assets/demo_stickers/question.png',
        useCount: 0,
      ),
      OpenStickerItem(
        id: 'demo_approve',
        label: '赞同',
        meaning: '收到、确认完成或表示认可',
        assetPath: 'assets/demo_stickers/approve.png',
        useCount: 0,
      ),
      OpenStickerItem(
        id: 'demo_cheer',
        label: '加油',
        meaning: '庆祝进展、鼓励打气或充满干劲',
        assetPath: 'assets/demo_stickers/cheer.png',
        useCount: 0,
      ),
    ];
  }
}
