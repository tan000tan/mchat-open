import 'package:agentic_web_search/agentic_web_search.dart';
import 'package:flutter/material.dart';
import 'package:pragmatic_sticker_engine/pragmatic_sticker_engine.dart';

enum WallpaperPreset {
  none('纯色默认', <Color>[]),
  indigoMist('Indigo Mist', <Color>[Color(0xFFEEF2FF), Color(0xFFF8FAFC)]),
  slateAurora('Slate Aurora', <Color>[Color(0xFFE0F2FE), Color(0xFFF1F5F9)]),
  warmDusk('Warm Dusk', <Color>[Color(0xFFFEF3C7), Color(0xFFF8FAFC)]);

  const WallpaperPreset(this.label, this.colors);

  final String label;
  final List<Color> colors;

  static WallpaperPreset parse(String? raw) {
    for (final WallpaperPreset p in WallpaperPreset.values) {
      if (p.name == raw) return p;
    }
    return WallpaperPreset.none;
  }
}

class ModelEntry {
  const ModelEntry({
    required this.id,
    required this.modelId,
    required this.displayName,
  });

  final String id;
  final String modelId;
  final String displayName;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'modelId': modelId,
    'displayName': displayName,
  };

  factory ModelEntry.fromJson(Map<String, dynamic> json) => ModelEntry(
    id: (json['id'] as String?) ?? '',
    modelId: (json['modelId'] as String?) ?? '',
    displayName: (json['displayName'] as String?) ?? '',
  );
}

class ProviderEntry {
  const ProviderEntry({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.apiKey,
    required this.models,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String apiKey;
  final List<ModelEntry> models;

  bool get isReady => baseUrl.trim().isNotEmpty && models.isNotEmpty;

  ProviderEntry copyWith({
    String? name,
    String? baseUrl,
    String? apiKey,
    List<ModelEntry>? models,
  }) => ProviderEntry(
    id: id,
    name: name ?? this.name,
    baseUrl: baseUrl ?? this.baseUrl,
    apiKey: apiKey ?? this.apiKey,
    models: models ?? this.models,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'baseUrl': baseUrl,
    'apiKey': apiKey,
    'models': models.map((ModelEntry m) => m.toJson()).toList(),
  };

  factory ProviderEntry.fromJson(Map<String, dynamic> json) {
    final Object? rawModels = json['models'];
    return ProviderEntry(
      id: (json['id'] as String?) ?? 'default',
      name: (json['name'] as String?) ?? 'Custom Endpoint',
      baseUrl: (json['baseUrl'] as String?) ?? '',
      apiKey: (json['apiKey'] as String?) ?? '',
      models: rawModels is List
          ? rawModels
                .whereType<Map<String, dynamic>>()
                .map(ModelEntry.fromJson)
                .toList()
          : <ModelEntry>[],
    );
  }
}

class OpenAppConfig {
  OpenAppConfig({
    required this.providers,
    required this.activeProviderId,
    required this.activeModelId,
    this.themeMode = ThemeMode.system,
    this.wallpaper = WallpaperPreset.none,
    this.demoMode = false,
    this.memoryEnabled = true,
    this.stickerFrequency = StickerFrequency.normal,
    this.selectorProviderId,
    this.selectorModelId,
    SearchConfig? searchConfig,
  }) : searchConfig = searchConfig ?? SearchConfig();

  factory OpenAppConfig.defaults() => OpenAppConfig(
    providers: const <ProviderEntry>[
      ProviderEntry(
        id: 'default',
        name: 'Custom Compatible API',
        baseUrl: '',
        apiKey: '',
        models: <ModelEntry>[
          ModelEntry(id: 'm1', modelId: 'gpt-4o-mini', displayName: 'GPT-4o Mini'),
        ],
      ),
    ],
    activeProviderId: 'default',
    activeModelId: 'm1',
  );

  final List<ProviderEntry> providers;
  final String activeProviderId;
  final String activeModelId;
  final ThemeMode themeMode;
  final WallpaperPreset wallpaper;
  final bool demoMode;
  final bool memoryEnabled;
  final StickerFrequency stickerFrequency;
  final String? selectorProviderId;
  final String? selectorModelId;
  final SearchConfig searchConfig;

  ProviderEntry? get activeProvider {
    for (final ProviderEntry p in providers) {
      if (p.id == activeProviderId) return p;
    }
    return providers.isEmpty ? null : providers.first;
  }

  ModelEntry? get activeModel {
    final ProviderEntry? p = activeProvider;
    if (p == null || p.models.isEmpty) return null;
    for (final ModelEntry m in p.models) {
      if (m.id == activeModelId) return m;
    }
    return p.models.first;
  }

  bool get hasConfiguredApi =>
      (activeProvider?.baseUrl.trim().isNotEmpty ?? false) &&
      (activeProvider?.apiKey.trim().isNotEmpty ?? false) &&
      activeModel != null;

  OpenAppConfig copyWith({
    List<ProviderEntry>? providers,
    String? activeProviderId,
    String? activeModelId,
    ThemeMode? themeMode,
    WallpaperPreset? wallpaper,
    bool? demoMode,
    bool? memoryEnabled,
    StickerFrequency? stickerFrequency,
    String? selectorProviderId,
    String? selectorModelId,
    bool clearSelector = false,
    SearchConfig? searchConfig,
  }) => OpenAppConfig(
    providers: providers ?? this.providers,
    activeProviderId: activeProviderId ?? this.activeProviderId,
    activeModelId: activeModelId ?? this.activeModelId,
    themeMode: themeMode ?? this.themeMode,
    wallpaper: wallpaper ?? this.wallpaper,
    demoMode: demoMode ?? this.demoMode,
    memoryEnabled: memoryEnabled ?? this.memoryEnabled,
    stickerFrequency: stickerFrequency ?? this.stickerFrequency,
    selectorProviderId: clearSelector
        ? null
        : (selectorProviderId ?? this.selectorProviderId),
    selectorModelId: clearSelector
        ? null
        : (selectorModelId ?? this.selectorModelId),
    searchConfig: searchConfig ?? this.searchConfig,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'providers': providers.map((ProviderEntry p) => p.toJson()).toList(),
    'activeProviderId': activeProviderId,
    'activeModelId': activeModelId,
    'themeMode': themeMode.name,
    'wallpaper': wallpaper.name,
    'demoMode': demoMode,
    'memoryEnabled': memoryEnabled,
    'stickerFrequency': stickerFrequency.name,
    'selectorProviderId': selectorProviderId,
    'selectorModelId': selectorModelId,
    'searchConfig': searchConfig.toJson(),
  };

  factory OpenAppConfig.fromJson(Map<String, dynamic> json) {
    final Object? rawProviders = json['providers'];
    final List<ProviderEntry> list = rawProviders is List
        ? rawProviders
              .whereType<Map<String, dynamic>>()
              .map(ProviderEntry.fromJson)
              .toList()
        : OpenAppConfig.defaults().providers;
    return OpenAppConfig(
      providers: list.isEmpty ? OpenAppConfig.defaults().providers : list,
      activeProviderId: (json['activeProviderId'] as String?) ?? 'default',
      activeModelId: (json['activeModelId'] as String?) ?? 'm1',
      themeMode: ThemeMode.values.firstWhere(
        (ThemeMode m) => m.name == json['themeMode'],
        orElse: () => ThemeMode.system,
      ),
      wallpaper: WallpaperPreset.parse(json['wallpaper'] as String?),
      demoMode: json['demoMode'] == true,
      memoryEnabled: (json['memoryEnabled'] as bool?) ?? true,
      stickerFrequency: StickerFrequency.parse(
        json['stickerFrequency'] as String?,
      ),
      selectorProviderId: json['selectorProviderId'] as String?,
      selectorModelId: json['selectorModelId'] as String?,
      searchConfig: SearchConfig.fromJson(json['searchConfig']),
    );
  }
}

enum OpenRole { user, assistant }

class OpenMessage {
  OpenMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.stickerAsset,
    this.stickerFilePath,
    this.trailingStickerAsset,
    this.trailingStickerFilePath,
    this.streaming = false,
    this.webPhase = WebPhase.idle,
    this.webStatus,
    List<WebSource>? webSources,
    List<String>? webQueries,
    this.tokenEstimate = 0,
  }) : webSources = webSources ?? <WebSource>[],
       webQueries = webQueries ?? <String>[];

  final String id;
  final OpenRole role;
  String content;
  final DateTime createdAt;
  String? stickerAsset;
  String? stickerFilePath;
  String? trailingStickerAsset;
  String? trailingStickerFilePath;
  bool streaming;
  WebPhase webPhase;
  String? webStatus;
  final List<WebSource> webSources;
  final List<String> webQueries;
  int tokenEstimate;

  bool get isUser => role == OpenRole.user;

  bool get hasWebTrace =>
      webSources.isNotEmpty ||
      webQueries.isNotEmpty ||
      webPhase == WebPhase.rewriting ||
      webPhase == WebPhase.searching ||
      webPhase == WebPhase.reading;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'role': role.name,
    'content': content,
    'createdAt': createdAt.toIso8601String(),
    'stickerAsset': stickerAsset,
    'stickerFilePath': stickerFilePath,
    'trailingStickerAsset': trailingStickerAsset,
    'trailingStickerFilePath': trailingStickerFilePath,
    'webQueries': webQueries,
    'webSources': webSources.map((WebSource s) => s.toJson()).toList(),
    'tokenEstimate': tokenEstimate,
  };

  factory OpenMessage.fromJson(Map<String, dynamic> json) => OpenMessage(
    id: (json['id'] as String?) ?? '',
    role: json['role'] == 'assistant' ? OpenRole.assistant : OpenRole.user,
    content: (json['content'] as String?) ?? '',
    createdAt:
        DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
        DateTime.now(),
    stickerAsset: json['stickerAsset'] as String?,
    stickerFilePath: json['stickerFilePath'] as String?,
    trailingStickerAsset: json['trailingStickerAsset'] as String?,
    trailingStickerFilePath: json['trailingStickerFilePath'] as String?,
    webQueries: (json['webQueries'] is List)
        ? (json['webQueries'] as List).whereType<String>().toList()
        : <String>[],
    webSources: (json['webSources'] is List)
        ? (json['webSources'] as List)
              .whereType<Map<String, dynamic>>()
              .map(WebSource.fromJson)
              .toList()
        : <WebSource>[],
    tokenEstimate: (json['tokenEstimate'] as num?)?.toInt() ?? 0,
  );
}

class OpenConversation {
  OpenConversation({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.pinned = false,
    List<OpenMessage>? messages,
  }) : messages = messages ?? <OpenMessage>[];

  final String id;
  String title;
  DateTime updatedAt;
  bool pinned;
  final List<OpenMessage> messages;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'updatedAt': updatedAt.toIso8601String(),
    'pinned': pinned,
    'messages': messages.map((OpenMessage m) => m.toJson()).toList(),
  };

  factory OpenConversation.fromJson(Map<String, dynamic> json) =>
      OpenConversation(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '新对话',
        updatedAt:
            DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
            DateTime.now(),
        pinned: json['pinned'] == true,
        messages: (json['messages'] is List)
            ? (json['messages'] as List)
                  .whereType<Map<String, dynamic>>()
                  .map(OpenMessage.fromJson)
                  .toList()
            : <OpenMessage>[],
      );
}

enum MemoryLayer { coreRule, userProfile, recentEvent }

class OpenMemoryEntry {
  OpenMemoryEntry({
    required this.id,
    required this.layer,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final MemoryLayer layer;
  String content;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'layer': layer.name,
    'content': content,
    'createdAt': createdAt.toIso8601String(),
  };

  factory OpenMemoryEntry.fromJson(Map<String, dynamic> json) =>
      OpenMemoryEntry(
        id: (json['id'] as String?) ?? '',
        layer: MemoryLayer.values.firstWhere(
          (MemoryLayer l) => l.name == json['layer'],
          orElse: () => MemoryLayer.recentEvent,
        ),
        content: (json['content'] as String?) ?? '',
        createdAt:
            DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
            DateTime.now(),
      );
}

class OpenStickerItem {
  const OpenStickerItem({
    required this.id,
    required this.label,
    required this.meaning,
    this.assetPath,
    this.filePath,
    this.useCount = 0,
  });

  final String id;
  final String label;
  final String meaning;
  final String? assetPath;
  final String? filePath;
  final int useCount;

  StickerProfile toProfile() => StickerProfile(
    id: id,
    label: label,
    meaning: meaning,
    filePath: filePath ?? assetPath ?? '',
    useCount: useCount,
  );

  OpenStickerItem copyWith({String? meaning, int? useCount}) => OpenStickerItem(
    id: id,
    label: label,
    meaning: meaning ?? this.meaning,
    assetPath: assetPath,
    filePath: filePath,
    useCount: useCount ?? this.useCount,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'label': label,
    'meaning': meaning,
    'assetPath': assetPath,
    'filePath': filePath,
    'useCount': useCount,
  };

  factory OpenStickerItem.fromJson(Map<String, dynamic> json) =>
      OpenStickerItem(
        id: (json['id'] as String?) ?? '',
        label: (json['label'] as String?) ?? '表情',
        meaning: (json['meaning'] as String?) ?? '',
        assetPath: json['assetPath'] as String?,
        filePath: json['filePath'] as String?,
        useCount: (json['useCount'] as num?)?.toInt() ?? 0,
      );
}
