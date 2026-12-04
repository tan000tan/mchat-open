import 'package:agentic_web_search/agentic_web_search.dart';
import 'package:flutter/material.dart';
import 'package:pragmatic_sticker_engine/pragmatic_sticker_engine.dart';

import '../core/open_chat_api.dart';
import '../core/open_storage.dart';
import '../models/open_models.dart';

/// 应用核心状态控制器，协调对话、联网搜索、表情包语义引擎、三层记忆与离线演示模式。
class OpenChatController extends ChangeNotifier {
  OpenChatController({OpenStorage? storage, this.enableDemoDelays = true})
      : _storage = storage ?? OpenStorage() {
    _plannerListener = (_) => notifyListeners();
    stickerPlanner.addDiagnosticListener(_plannerListener);
  }

  final OpenStorage _storage;
  final bool enableDemoDelays;
  final OpenChatApi _chatApi = OpenChatApi();
  final StickerSocialTracker socialTracker = StickerSocialTracker();
  final PragmaticStickerPlanner stickerPlanner = PragmaticStickerPlanner();
  late final void Function(StickerDiagnostic?) _plannerListener;

  OpenAppConfig _config = OpenAppConfig.defaults();
  List<OpenConversation> _conversations = [];
  String? _activeConversationId;
  bool _activeTemporary = false;
  bool _webSearchEnabled = false;
  List<OpenMemoryEntry> _memories = [];
  List<OpenStickerItem> _stickers = OpenStorage.defaultDemoStickers();

  bool _isLoaded = false;
  bool _isSending = false;
  WebPhase _webPhase = WebPhase.idle;
  String? _webStatusText;

  OpenAppConfig get config => _config;
  List<OpenConversation> get conversations => List.unmodifiable(_conversations);
  List<OpenMemoryEntry> get memories => List.unmodifiable(_memories);
  List<OpenStickerItem> get stickers => List.unmodifiable(_stickers);
  bool get isLoaded => _isLoaded;
  bool get isSending => _isSending;
  bool get isTemporaryMode => _activeTemporary;
  bool get webSearchEnabled => _webSearchEnabled;
  WebPhase get webPhase => _webPhase;
  String? get webStatusText => _webStatusText;

  OpenConversation get activeConversation {
    if (_conversations.isEmpty) {
      final initial = OpenConversation(
        id: 'conv_initial',
        title: '新对话',
        updatedAt: DateTime.now(),
      );
      _conversations = [initial];
      _activeConversationId = initial.id;
      return initial;
    }
    return _conversations.firstWhere(
      (c) => c.id == _activeConversationId,
      orElse: () => _conversations.first,
    );
  }

  List<OpenConversation> get sortedConversations {
    final copy = [..._conversations];
    copy.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return copy;
  }

  Future<void> initialize() async {
    if (_isLoaded) return;
    _config = await _storage.loadConfig();
    _conversations = await _storage.loadConversations();
    _memories = await _storage.loadMemories();
    _stickers = await _storage.loadStickers();
    if (_conversations.isEmpty) {
      _conversations = [
        OpenConversation(
          id: 'conv_${DateTime.now().millisecondsSinceEpoch}',
          title: '新对话',
          updatedAt: DateTime.now(),
        ),
      ];
    }
    _activeConversationId = _conversations.first.id;
    _isLoaded = true;
    notifyListeners();
  }

  @override
  void dispose() {
    stickerPlanner.removeDiagnosticListener(_plannerListener);
    super.dispose();
  }

  Future<void> updateConfig(OpenAppConfig next) async {
    _config = next;
    notifyListeners();
    await _storage.saveConfig(next);
  }

  Future<void> enterDemoMode() async {
    await updateConfig(_config.copyWith(demoMode: true));
  }

  Future<void> exitDemoMode() async {
    await updateConfig(_config.copyWith(demoMode: false));
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await updateConfig(_config.copyWith(themeMode: mode));
  }

  Future<void> setWallpaperPreset(WallpaperPreset preset) async {
    await updateConfig(_config.copyWith(wallpaper: preset));
  }

  void toggleWebSearch() {
    _webSearchEnabled = !_webSearchEnabled;
    notifyListeners();
  }

  Future<void> updateSearchConfig(SearchConfig nextSearch) async {
    await updateConfig(_config.copyWith(searchConfig: nextSearch));
  }

  Future<void> setStickerFrequency(StickerFrequency frequency) async {
    await updateConfig(_config.copyWith(stickerFrequency: frequency));
  }

  Future<void> setStickerSelectorModel(String modelId) async {
    if (modelId.isEmpty) {
      await updateConfig(_config.copyWith(clearSelector: true));
    } else {
      await updateConfig(
        _config.copyWith(
          selectorProviderId: _config.activeProviderId,
          selectorModelId: modelId,
        ),
      );
    }
  }

  Future<void> selectModel(String providerId, String modelId) async {
    await updateConfig(
      _config.copyWith(
        activeProviderId: providerId,
        activeModelId: modelId,
      ),
    );
  }

  Future<void> createNewConversation({bool temporary = false}) async {
    _activeTemporary = temporary;
    final conv = OpenConversation(
      id: 'conv_${DateTime.now().microsecondsSinceEpoch}',
      title: temporary ? '临时对话' : '新对话',
      updatedAt: DateTime.now(),
    );
    _conversations = [conv, ..._conversations];
    _activeConversationId = conv.id;
    notifyListeners();
    if (!temporary) {
      await _storage.saveConversations(_conversations);
    }
  }

  void selectConversation(String id) {
    _activeTemporary = false;
    _activeConversationId = id;
    notifyListeners();
  }

  Future<void> togglePinConversation(String id) async {
    for (final c in _conversations) {
      if (c.id == id) {
        c.pinned = !c.pinned;
      }
    }
    notifyListeners();
    await _storage.saveConversations(_conversations);
  }

  Future<void> toggleTemporaryActiveConversation() async {
    await createNewConversation(temporary: !_activeTemporary);
  }

  Future<void> deleteConversation(String id) async {
    _conversations = _conversations.where((c) => c.id != id).toList();
    if (_conversations.isEmpty) {
      _conversations = [
        OpenConversation(
          id: 'conv_${DateTime.now().microsecondsSinceEpoch}',
          title: '新对话',
          updatedAt: DateTime.now(),
        ),
      ];
    }
    if (_activeConversationId == id ||
        !_conversations.any((c) => c.id == _activeConversationId)) {
      _activeConversationId = _conversations.first.id;
    }
    notifyListeners();
    await _storage.saveConversations(_conversations);
  }

  Future<void> addMemory({
    required MemoryLayer layer,
    required String content,
  }) async {
    final entry = OpenMemoryEntry(
      id: 'mem_${DateTime.now().microsecondsSinceEpoch}',
      layer: layer,
      content: content.trim(),
      createdAt: DateTime.now(),
    );
    _memories = [entry, ..._memories];
    notifyListeners();
    await _storage.saveMemories(_memories);
  }

  Future<void> deleteMemory(String id) async {
    _memories = _memories.where((m) => m.id != id).toList();
    notifyListeners();
    await _storage.saveMemories(_memories);
  }

  Future<void> reorderStickers(int oldIndex, int newIndex) async {
    final next = [..._stickers];
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    _stickers = next;
    notifyListeners();
    await _storage.saveStickers(_stickers);
  }

  Future<void> addCustomSticker({
    required String label,
    required String meaning,
    String assetPath = 'assets/demo_stickers/cheer.png',
  }) async {
    final item = OpenStickerItem(
      id: 'stk_${DateTime.now().microsecondsSinceEpoch}',
      label: label.trim().isEmpty ? '自定义' : label.trim(),
      meaning: meaning.trim().isEmpty ? '自定义几何表情' : meaning.trim(),
      assetPath: assetPath,
      useCount: 0,
    );
    _stickers = [..._stickers, item];
    notifyListeners();
    await _storage.saveStickers(_stickers);
  }

  Future<void> removeSticker(String id) async {
    _stickers = _stickers.where((s) => s.id != id).toList();
    notifyListeners();
    await _storage.saveStickers(_stickers);
  }

  Future<void> _incrementStickerUsage(String stickerId) async {
    _stickers = _stickers
        .map(
          (s) => s.id == stickerId ? s.copyWith(useCount: s.useCount + 1) : s,
        )
        .toList();
    await _storage.saveStickers(_stickers);
  }

  void _appendMessage(String convId, OpenMessage msg) {
    final conv = _conversations.firstWhere((c) => c.id == convId);
    if (conv.messages.isEmpty &&
        msg.role == OpenRole.user &&
        !_activeTemporary &&
        msg.content.trim().isNotEmpty) {
      final t = msg.content.trim();
      conv.title = t.length > 18 ? '${t.substring(0, 18)}...' : t;
    }
    conv.updatedAt = DateTime.now();
    conv.messages.add(msg);
    notifyListeners();
  }

  void _updateMessage(String convId, String msgId, OpenMessage updated) {
    final conv = _conversations.firstWhere((c) => c.id == convId);
    final idx = conv.messages.indexWhere((m) => m.id == msgId);
    if (idx != -1) {
      conv.messages[idx] = updated;
      conv.updatedAt = DateTime.now();
      notifyListeners();
    }
  }

  Future<void> sendUserSticker(OpenStickerItem sticker) async {
    if (_isSending) return;
    final conv = activeConversation;
    socialTracker.recordUserSticker(conv.id, sticker.id);
    await _incrementStickerUsage(sticker.id);

    final userMsg = OpenMessage(
      id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
      role: OpenRole.user,
      content: '',
      stickerAsset: sticker.assetPath,
      stickerFilePath: sticker.filePath,
      createdAt: DateTime.now(),
    );
    _appendMessage(conv.id, userMsg);
    if (!_activeTemporary) {
      await _storage.saveConversations(_conversations);
    }

    await _respondAfterUserInput(
      convId: conv.id,
      userText: '[用户发送了表情包：${sticker.label}（${sticker.meaning}）]',
      preferredDemoScenario: 'sticker_only',
    );
  }

  Future<void> sendUserText(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSending) return;

    final conv = activeConversation;
    final userMsg = OpenMessage(
      id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
      role: OpenRole.user,
      content: text,
      createdAt: DateTime.now(),
    );
    _appendMessage(conv.id, userMsg);
    if (!_activeTemporary) {
      await _storage.saveConversations(_conversations);
    }

    String? demoScenario;
    if (text.contains('仅发') || text.contains('sticker_only')) {
      demoScenario = 'sticker_only';
    } else if (text.contains('文字') && text.contains('表情')) {
      demoScenario = 'text_and_sticker';
    } else if (text.contains('搜索') ||
        text.contains('联网') ||
        _webSearchEnabled) {
      demoScenario = 'web_search';
    }

    await _respondAfterUserInput(
      convId: conv.id,
      userText: text,
      preferredDemoScenario: demoScenario,
    );
  }

  Future<void> runDemoScenario(String scenarioKey) async {
    if (_isSending) return;
    if (!_config.demoMode) {
      await enterDemoMode();
    }
    switch (scenarioKey) {
      case 'web_search':
        await sendUserText('演示：双源联网搜索 Flutter 本地 AI 架构');
        break;
      case 'sticker_only':
        await sendUserText('演示：仅发一个庆祝表情包（sticker_only）');
        break;
      case 'text_and_sticker':
      default:
        await sendUserText('演示：文字回复并搭配合适表情包（text_and_sticker）');
        break;
    }
  }

  Future<void> _respondAfterUserInput({
    required String convId,
    required String userText,
    String? preferredDemoScenario,
  }) async {
    _isSending = true;
    notifyListeners();

    final assistantId = 'msg_${DateTime.now().microsecondsSinceEpoch}_ai';
    _appendMessage(
      convId,
      OpenMessage(
        id: assistantId,
        role: OpenRole.assistant,
        content: '',
        streaming: true,
        createdAt: DateTime.now(),
      ),
    );

    try {
      if (_config.demoMode || !_config.hasConfiguredApi) {
        await _executeOfflineDemoTurn(
          convId: convId,
          assistantId: assistantId,
          userText: userText,
          scenario: preferredDemoScenario ?? 'text_and_sticker',
        );
      } else {
        await _executeLiveTurn(
          convId: convId,
          assistantId: assistantId,
          userText: userText,
        );
      }
    } catch (e) {
      _updateMessage(
        convId,
        assistantId,
        OpenMessage(
          id: assistantId,
          role: OpenRole.assistant,
          content: '请求异常：$e',
          createdAt: DateTime.now(),
        ),
      );
    } finally {
      _isSending = false;
      _webPhase = WebPhase.idle;
      _webStatusText = null;
      notifyListeners();
      if (!_activeTemporary) {
        await _storage.saveConversations(_conversations);
      }
    }
  }

  Future<void> _executeOfflineDemoTurn({
    required String convId,
    required String assistantId,
    required String userText,
    required String scenario,
  }) async {
    if (scenario == 'web_search') {
      _webPhase = WebPhase.searching;
      _webStatusText = '正在并发检索知乎与 Keen 公开摘要...';
      notifyListeners();
      if (enableDemoDelays) {
        await Future<void>.delayed(const Duration(milliseconds: 90));
      }

      _webPhase = WebPhase.reading;
      _webStatusText = '正在抽取双源核心段落与引文...';
      notifyListeners();
      if (enableDemoDelays) {
        await Future<void>.delayed(const Duration(milliseconds: 90));
      }

      _webPhase = WebPhase.done;
      _webStatusText = '正在生成带溯源引用的回答...';
      notifyListeners();

      const demoSources = [
        WebSource(
          title: '移动端智能体混合架构实践：本地状态机与流式渲染',
          url: 'https://example.org/demo/mobile-agent-architecture',
          siteName: 'example.org',
          snippet: '通过本地三层记忆与异步工具编排，可在弱网或离线环境中保持极速交互响应。',
          engineTag: '知乎直答（演示）',
        ),
        WebSource(
          title: 'Agentic Web Search: Dual-Source Rerank & Tracing',
          url: 'https://example.org/demo/agentic-web-search',
          siteName: 'example.org',
          snippet: 'Concurrent dual-source retrieval improves factual coverage with deterministic citation traces.',
          engineTag: 'Keenable（演示）',
        ),
      ];

      const demoReply =
          '以下是基于**离线演示双源检索**整理的摘要：\n\n'
          '1. **状态与检索解耦**：`agentic_web_search` 通过 `SearchService` 统一多源查询与网页正文抽取，并输出 `WebPhase` 实时进度 [1]。\n'
          '2. **可折叠溯源胶囊**：每条引用均保留来源标签与域名，点击上方溯源卡片即可展开核查原文摘要 [2]。\n\n'
          '> 当前运行在**离线演示模式**，以上检索结果与引文均来自本地脚本，未发起真实网络请求。';

      _updateMessage(
        convId,
        assistantId,
        OpenMessage(
          id: assistantId,
          role: OpenRole.assistant,
          content: demoReply,
          webSources: demoSources,
          createdAt: DateTime.now(),
        ),
      );
      socialTracker.recordAiTextOnly(convId);
      return;
    }

    final decision = await stickerPlanner.plan(
      frequency: _config.stickerFrequency == StickerFrequency.off
          ? StickerFrequency.normal
          : _config.stickerFrequency,
      items: _stickers.map((s) => s.toProfile()).toList(),
      conversationContext: userText,
      recentAiIds: socialTracker.recentAiIds(convId),
      recentUserIds: socialTracker.recentUserIds(convId),
      burstCount: socialTracker.burstCount(convId),
      completer: (_, _) async {
        if (scenario == 'sticker_only') {
          return '{"frame":"play","mode":"sticker_only","act":"替字表态","reason":"离线演示：纯发庆祝表情","confidence":0.95,"id":"demo_cheer"}';
        }
        return '{"frame":"play","mode":"text_and_sticker","act":"补刀反差","reason":"离线演示：文本搭配赞同表情","confidence":0.92,"id":"demo_approve"}';
      },
    );

    OpenStickerItem? chosen;
    if (decision.sticker != null) {
      chosen = _stickers.firstWhere(
        (s) => s.id == decision.sticker!.id,
        orElse: () => _stickers.first,
      );
      socialTracker.recordAiSticker(convId, chosen.id);
      await _incrementStickerUsage(chosen.id);
    } else {
      socialTracker.recordAiTextOnly(convId);
    }

    final replyText = decision.isStickerOnly
        ? ''
        : '已为你完成本地演示调度！当前引擎判定为 `${decision.mode}`，文字与表情包均归属于同一条气泡与单排操作栏。';

    _updateMessage(
      convId,
      assistantId,
      OpenMessage(
        id: assistantId,
        role: OpenRole.assistant,
        content: replyText,
        stickerAsset: decision.isStickerOnly ? chosen?.assetPath : null,
        trailingStickerAsset:
            decision.isTextAndSticker ? chosen?.assetPath : null,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> _executeLiveTurn({
    required String convId,
    required String assistantId,
    required String userText,
  }) async {
    final provider = _config.activeProvider;
    final model = _config.activeModel;
    if (provider == null || model == null || provider.apiKey.trim().isEmpty) {
      throw StateError('请先配置有效的模型供应商 API Key 或开启离线演示模式');
    }

    List<WebSource> sources = const [];
    String contextBlock = '';

    if (_webSearchEnabled) {
      final research = AgenticWebResearch(
        search: SearchService(),
      );
      final webResult = await research.run(
        searchConfig: _config.searchConfig,
        userText: userText,
        recentContextLines: activeConversation.messages
            .where((m) => m.id != assistantId && m.content.trim().isNotEmpty)
            .take(6)
            .map((m) => '${m.isUser ? "用户" : "助手"}: ${m.content}')
            .toList(),
        manualSearch: true,
        llmCompleter: (sys, usr) => _chatApi.completeOnce(
          provider: provider,
          model: model,
          messages: [
            {'role': 'system', 'content': sys},
            {'role': 'user', 'content': usr},
          ],
        ),
        onPhase: (phase, status) {
          _webPhase = phase;
          _webStatusText = status;
          notifyListeners();
        },
      );
      sources = webResult.sources;
      contextBlock = webResult.buildContextBlock();
    }

    final memorySnippet = _memories.isEmpty
        ? ''
        : '\n\n[用户长期记忆]\n${_memories.take(8).map((m) => '- [${m.layer.name}] ${m.content}').join('\n')}';

    final systemPrompt =
        '你是 MChat Open，一个简洁、准确、诚实的开源 AI 助手。'
        '$memorySnippet'
        '${contextBlock.isEmpty ? '' : '\n\n$contextBlock'}';

    final history = activeConversation.messages
        .where((m) => m.id != assistantId && m.content.trim().isNotEmpty)
        .take(12)
        .map(
          (m) => {
            'role': m.role == OpenRole.user ? 'user' : 'assistant',
            'content': m.content,
          },
        )
        .toList();

    final buffer = StringBuffer();
    await for (final chunk in _chatApi.streamChat(
      provider: provider,
      model: model,
      messages: [
        {'role': 'system', 'content': systemPrompt},
        ...history,
      ],
    )) {
      buffer.write(chunk);
      _updateMessage(
        convId,
        assistantId,
        OpenMessage(
          id: assistantId,
          role: OpenRole.assistant,
          content: buffer.toString(),
          streaming: true,
          webSources: sources,
          createdAt: DateTime.now(),
        ),
      );
    }

    final finalText = buffer.toString().trim();
    final selectorModel = _config.selectorModelId?.isNotEmpty == true
        ? ModelEntry(
            id: _config.selectorModelId!,
            modelId: _config.selectorModelId!,
            displayName: _config.selectorModelId!,
          )
        : model;

    final decision = await stickerPlanner.plan(
      frequency: _config.stickerFrequency,
      items: _stickers.map((s) => s.toProfile()).toList(),
      conversationContext: '$userText\n助手拟回复：$finalText',
      recentAiIds: socialTracker.recentAiIds(convId),
      recentUserIds: socialTracker.recentUserIds(convId),
      burstCount: socialTracker.burstCount(convId),
      completer: (sys, usr) => _chatApi.completeOnce(
        provider: provider,
        model: selectorModel,
        messages: [
          {'role': 'system', 'content': sys},
          {'role': 'user', 'content': usr},
        ],
      ),
    );

    OpenStickerItem? chosen;
    if (decision.sticker != null) {
      chosen = _stickers.firstWhere(
        (s) => s.id == decision.sticker!.id,
        orElse: () => _stickers.first,
      );
      socialTracker.recordAiSticker(convId, chosen.id);
      await _incrementStickerUsage(chosen.id);
    } else {
      socialTracker.recordAiTextOnly(convId);
    }

    _updateMessage(
      convId,
      assistantId,
      OpenMessage(
        id: assistantId,
        role: OpenRole.assistant,
        content: decision.isStickerOnly ? '' : finalText,
        stickerAsset: decision.isStickerOnly ? chosen?.assetPath : null,
        trailingStickerAsset:
            decision.isTextAndSticker ? chosen?.assetPath : null,
        webSources: sources,
        createdAt: DateTime.now(),
      ),
    );
  }
}
