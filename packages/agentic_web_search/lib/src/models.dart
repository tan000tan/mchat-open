library;

/// A single search result returned by a search engine.
class SearchResult {
  const SearchResult({
    required this.title,
    required this.url,
    this.snippet = '',
    this.siteName,
    this.publishedDate,
    this.engineTag,
  });

  factory SearchResult.fromJson(Map<String, dynamic> json) => SearchResult(
    title: ((json['title'] as String?) ?? '').trim(),
    url: ((json['url'] as String?) ?? '').trim(),
    snippet: ((json['snippet'] as String?) ?? '').trim(),
    siteName: _nullableText(json['siteName']),
    publishedDate: _nullableText(json['publishedDate']),
    engineTag: _nullableText(json['engineTag']),
  );

  final String title;
  final String url;
  final String snippet;
  final String? siteName;
  final String? publishedDate;
  final String? engineTag;

  bool get isUsable => url.isNotEmpty && title.isNotEmpty;

  String get sourceLabel {
    final String site = (siteName ?? '').trim();
    if (site.isNotEmpty) return site;
    return domainOf(url);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title,
    'url': url,
    'snippet': snippet,
    'siteName': siteName,
    'publishedDate': publishedDate,
    if (engineTag != null) 'engineTag': engineTag,
  };
}

/// Persisted web source metadata attached to an assistant message.
class WebSource {
  const WebSource({
    required this.title,
    required this.url,
    this.siteName,
    this.snippet = '',
    this.publishedDate,
    this.engineTag,
  });

  factory WebSource.fromResult(SearchResult result) => WebSource(
    title: result.title,
    url: result.url,
    siteName: result.siteName,
    snippet: result.snippet,
    publishedDate: result.publishedDate,
    engineTag: result.engineTag,
  );

  factory WebSource.fromJson(Map<String, dynamic> json) => WebSource(
    title: ((json['title'] as String?) ?? '').trim(),
    url: ((json['url'] as String?) ?? '').trim(),
    siteName: _nullableText(json['siteName']),
    snippet: ((json['snippet'] as String?) ?? '').trim(),
    publishedDate: _nullableText(json['publishedDate']),
    engineTag: _nullableText(json['engineTag']),
  );

  final String title;
  final String url;
  final String? siteName;
  final String snippet;
  final String? publishedDate;
  final String? engineTag;

  String get sourceLabel {
    final String site = (siteName ?? '').trim();
    if (site.isNotEmpty) return site;
    return domainOf(url);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title,
    'url': url,
    'snippet': snippet,
    'siteName': siteName,
    'publishedDate': publishedDate,
    if (engineTag != null) 'engineTag': engineTag,
  };
}

/// Fetched full-page Markdown/text content.
class WebPageRead {
  const WebPageRead({
    required this.url,
    required this.title,
    required this.content,
    this.fromCloud = false,
  });

  final String url;
  final String title;
  final String content;
  final bool fromCloud;

  String get domain => domainOf(url);

  Map<String, dynamic> toJson() => <String, dynamic>{
    'url': url,
    'title': title,
    'domain': domain,
    'fromCloud': fromCloud,
  };
}

/// Execution phases of the client-side agentic search pipeline.
enum WebPhase {
  idle,
  rewriting,
  searching,
  reading,
  done,
  skipped,
  failed,
}

/// Metadata describing a supported search engine.
class SearchEngineMeta {
  const SearchEngineMeta({
    required this.id,
    required this.label,
    required this.description,
    required this.domestic,
    required this.needsKey,
    this.baseUrlHint = '',
    this.keyHint = '',
  });

  final String id;
  final String label;
  final String description;
  final bool domestic;
  final bool needsKey;
  final String baseUrlHint;
  final String keyHint;
}

/// Built-in search engine registry constants.
class SearchEngines {
  const SearchEngines._();

  static const String smartDual = 'smart_dual';
  static const String zhihu = 'zhihu';
  static const String keenable = 'keenable';
  static const String bocha = 'bocha';
  static const String tavily = 'tavily';
  static const String custom = 'custom';

  static const String defaultEngine = smartDual;

  static const String defaultZhihuBaseUrl = 'https://developer.zhihu.com';
  static const String keenableSearchEndpoint =
      'https://api.keenable.ai/v1/search';
  static const String keenablePublicSearchEndpoint =
      'https://api.keenable.ai/v1/search/public';
  static const String keenableFetchEndpoint =
      'https://api.keenable.ai/v1/fetch';
  static const String keenablePublicFetchEndpoint =
      'https://api.keenable.ai/v1/fetch/public';
  static const String bochaEndpoint = 'https://api.bochaai.com/v1/web-search';
  static const String tavilyEndpoint = 'https://api.tavily.com/search';

  static const List<SearchEngineMeta> all = <SearchEngineMeta>[
    SearchEngineMeta(
      id: smartDual,
      label: '智能双源（推荐）',
      description: '知乎全网/问答 + Keenable 双源智能路由、并发融合与正文直读',
      domestic: true,
      needsKey: false,
    ),
    SearchEngineMeta(
      id: zhihu,
      label: '知乎开放平台',
      description: '知乎全网搜索与知乎问答检索，中文高质量讨论与长文直连',
      domestic: true,
      needsKey: true,
      baseUrlHint: defaultZhihuBaseUrl,
      keyHint: '知乎开放平台 Access Secret',
    ),
    SearchEngineMeta(
      id: bocha,
      label: '博查 Bocha',
      description: '国内直连备选，摘要质量高，自带 summary 字段',
      domestic: true,
      needsKey: true,
      keyHint: 'Bocha API Key',
    ),
    SearchEngineMeta(
      id: keenable,
      label: 'Keenable AI 搜索',
      description: '海外/开源/文档检索与 Markdown 正文直读（Key 可选，留空走公开端点）',
      domestic: false,
      needsKey: false,
      keyHint: '可选：填写 Keenable API Key，留空使用公开接口',
    ),
    SearchEngineMeta(
      id: tavily,
      label: 'Tavily',
      description: '海外通用 AI 搜索接口，需配置 API Key',
      domestic: false,
      needsKey: true,
      keyHint: 'Tavily API Key',
    ),
    SearchEngineMeta(
      id: custom,
      label: '自定义 / SearXNG',
      description: '自建 SearXNG 或任意兼容 Serper 风格的自定义接口',
      domestic: false,
      needsKey: false,
      baseUrlHint: 'https://your-searxng.example.com/search',
      keyHint: '可选：Bearer 口令',
    ),
  ];

  static List<SearchEngineMeta> get domesticEngines =>
      all.where((SearchEngineMeta e) => e.domestic).toList();

  static List<SearchEngineMeta> get advancedEngines =>
      all.where((SearchEngineMeta e) => !e.domestic).toList();

  static SearchEngineMeta metaOf(String id) {
    for (final SearchEngineMeta meta in all) {
      if (meta.id == id) return meta;
    }
    return all.first;
  }

  static bool isKnown(String id) =>
      all.any((SearchEngineMeta e) => e.id == id);
}

/// Search configuration with zero hardcoded credentials.
class SearchConfig {
  SearchConfig({
    this.activeEngine = SearchEngines.defaultEngine,
    Map<String, String>? apiKeys,
    this.customBaseUrl = '',
    this.zhihuBaseUrl = SearchEngines.defaultZhihuBaseUrl,
    this.maxResults = defaultMaxResults,
    this.enableSmartAutoSearch = false,
    this.enableUrlAutoRead = true,
  }) : apiKeys = apiKeys ?? <String, String>{};

  factory SearchConfig.fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return SearchConfig();
    final Map<String, String> keys = <String, String>{};
    final Object? rawKeys = raw['apiKeys'];
    if (rawKeys is Map) {
      rawKeys.forEach((Object? k, Object? v) {
        if (k is String && v is String && v.trim().isNotEmpty) {
          keys[k] = v.trim();
        }
      });
    }
    final String active = sanitizeEngineId(raw['activeEngine'] as String?);
    final String rawZhihuBase = ((raw['zhihuBaseUrl'] as String?) ?? '').trim();
    return SearchConfig(
      activeEngine: active,
      apiKeys: keys,
      customBaseUrl: ((raw['customBaseUrl'] as String?) ?? '').trim(),
      zhihuBaseUrl: migrateZhihuBaseUrl(rawZhihuBase),
      maxResults: sanitizeMaxResults(raw['maxResults'] as num?),
      enableSmartAutoSearch: (raw['enableSmartAutoSearch'] as bool?) ?? false,
      enableUrlAutoRead: (raw['enableUrlAutoRead'] as bool?) ?? true,
    );
  }

  static const int defaultMaxResults = 6;
  static const int minMaxResults = 3;
  static const int maxMaxResults = 10;

  String activeEngine;
  Map<String, String> apiKeys;
  String customBaseUrl;
  String zhihuBaseUrl;
  int maxResults;
  bool enableSmartAutoSearch;
  bool enableUrlAutoRead;

  String keyOf(String engine) => (apiKeys[engine] ?? '').trim();

  String get activeKey => keyOf(activeEngine);

  bool get hasZhihuKey => keyOf(SearchEngines.zhihu).isNotEmpty;

  String get effectiveZhihuBaseUrl => migrateZhihuBaseUrl(zhihuBaseUrl);

  static String migrateZhihuBaseUrl(String raw) {
    final String trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return SearchEngines.defaultZhihuBaseUrl;
    final String lower = trimmed.toLowerCase();
    if (lower == 'https://openapi.zhihu.com' ||
        lower == 'http://openapi.zhihu.com') {
      return SearchEngines.defaultZhihuBaseUrl;
    }
    return trimmed;
  }

  SearchEngineMeta get activeMeta => SearchEngines.metaOf(activeEngine);

  bool get canSearch {
    if (activeEngine == SearchEngines.smartDual ||
        activeEngine == SearchEngines.keenable) {
      return true;
    }
    if (activeEngine == SearchEngines.custom) {
      return customBaseUrl.trim().isNotEmpty;
    }
    return activeKey.isNotEmpty;
  }

  SearchConfig withKey(String engine, String key) {
    final Map<String, String> next = <String, String>{...apiKeys};
    final String trimmed = key.trim();
    if (trimmed.isEmpty) {
      next.remove(engine);
    } else {
      next[engine] = trimmed;
    }
    return copyWith(apiKeys: next);
  }

  SearchConfig copyWith({
    String? activeEngine,
    Map<String, String>? apiKeys,
    String? customBaseUrl,
    String? zhihuBaseUrl,
    int? maxResults,
    bool? enableSmartAutoSearch,
    bool? enableUrlAutoRead,
  }) => SearchConfig(
    activeEngine: activeEngine ?? this.activeEngine,
    apiKeys: apiKeys ?? this.apiKeys,
    customBaseUrl: customBaseUrl ?? this.customBaseUrl,
    zhihuBaseUrl: zhihuBaseUrl ?? this.zhihuBaseUrl,
    maxResults: maxResults ?? this.maxResults,
    enableSmartAutoSearch: enableSmartAutoSearch ?? this.enableSmartAutoSearch,
    enableUrlAutoRead: enableUrlAutoRead ?? this.enableUrlAutoRead,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'activeEngine': activeEngine,
    'apiKeys': apiKeys,
    'customBaseUrl': customBaseUrl,
    'zhihuBaseUrl': zhihuBaseUrl,
    'maxResults': maxResults,
    'enableSmartAutoSearch': enableSmartAutoSearch,
    'enableUrlAutoRead': enableUrlAutoRead,
  };

  static String sanitizeEngineId(String? value) {
    final String id = (value ?? '').trim();
    return SearchEngines.isKnown(id) ? id : SearchEngines.defaultEngine;
  }

  static int sanitizeMaxResults(num? value) {
    if (value == null) return defaultMaxResults;
    final int n = value.toInt();
    if (n < minMaxResults) return minMaxResults;
    if (n > maxMaxResults) return maxMaxResults;
    return n;
  }
}

/// Extracts a clean domain name from [url].
String domainOf(String url) {
  String host = Uri.tryParse(url.trim())?.host ?? '';
  if (host.isEmpty) {
    final Match? match = RegExp(
      r'^https?://([^/]+)',
      caseSensitive: false,
    ).firstMatch(url.trim());
    host = match?.group(1) ?? '';
  }
  host = host.toLowerCase();
  if (host.startsWith('www.')) host = host.substring(4);
  return host;
}

String? _nullableText(Object? value) {
  if (value is String) {
    final String text = value.trim();
    return text.isEmpty ? null : text;
  }
  return null;
}
