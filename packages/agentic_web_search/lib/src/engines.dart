library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// HTTP request descriptor built by a [SearchEngine].
class SearchRequest {
  const SearchRequest({required this.url, this.headers = const {}, this.body});

  final String url;
  final Map<String, String> headers;
  final Map<String, dynamic>? body;

  bool get isPost => body != null;

  String get bodyString => body == null ? '' : jsonEncode(body);

  Map<String, String> get requestHeaders => <String, String>{
    'Accept': 'application/json',
    if (isPost) 'Content-Type': 'application/json; charset=utf-8',
    ...headers,
  };
}

/// Search exception carrying a human-readable message.
class SearchException implements Exception {
  const SearchException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Abstract search engine adapter.
abstract class SearchEngine {
  const SearchEngine();

  String get id;

  String? configError(SearchConfig config);

  SearchRequest buildRequest({
    required SearchConfig config,
    required String query,
    required int maxResults,
  });

  List<SearchResult> parse(String body, {required int maxResults});
}

/// Zhihu Open Platform engine supporting `global_search` and `zhihu_search`.
class ZhihuSearchEngine extends SearchEngine {
  const ZhihuSearchEngine({this.zhihuOnly = false});

  final bool zhihuOnly;

  @override
  String get id => SearchEngines.zhihu;

  String get engineTag => zhihuOnly ? '知乎问答' : '知乎全网';

  @override
  String? configError(SearchConfig config) {
    if (config.keyOf(SearchEngines.zhihu).isEmpty) {
      return '知乎开放平台未填写 Access Secret';
    }
    return null;
  }

  @override
  SearchRequest buildRequest({
    required SearchConfig config,
    required String query,
    required int maxResults,
  }) {
    final String base = config.effectiveZhihuBaseUrl;
    final String endpoint = zhihuOnly
        ? '$base/api/v1/content/zhihu_search'
        : '$base/api/v1/content/global_search';
    final Uri uri = Uri.parse(endpoint).replace(
      queryParameters: <String, String>{
        'Query': query,
        'Count': '$maxResults',
      },
    );
    String secret = config.keyOf(SearchEngines.zhihu).trim();
    if (secret.toLowerCase().startsWith('bearer ')) {
      secret = secret.substring(7).trim();
    }
    final int ts = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    return SearchRequest(
      url: uri.toString(),
      headers: <String, String>{
        'Authorization': 'Bearer $secret',
        'X-Request-Timestamp': '$ts',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    );
  }

  @override
  List<SearchResult> parse(String body, {required int maxResults}) {
    final Map<String, dynamic>? root = _decodeMap(body);
    if (root == null) return const <SearchResult>[];

    final Object? rawCode = _ciGet(root, const <String>['Code', 'code']);
    final int? bizCode = rawCode is num
        ? rawCode.toInt()
        : int.tryParse(rawCode?.toString().trim() ?? '');
    if (bizCode != null && bizCode != 0) {
      final String bizMsg = _text(
        _ciGet(root, const <String>['Message', 'message', 'msg']),
      );
      throw SearchException(
        '知乎接口错误 (Code $bizCode): ${bizMsg.isEmpty ? '未知错误' : bizMsg}',
      );
    }

    final Object? rawData = _ciGet(root, const <String>['Data', 'data']);
    final Map<String, dynamic>? dataMap = _asMap(rawData);
    final List<Map<String, dynamic>>? values =
        _asList(
          dataMap == null
              ? null
              : _ciGet(dataMap, const <String>[
                  'Items',
                  'items',
                  'List',
                  'list',
                  'Results',
                  'results',
                ]),
        ) ??
        _asList(rawData) ??
        _asList(
          _ciGet(root, const <String>[
            'Items',
            'items',
            'Results',
            'results',
          ]),
        );

    return _collect(values, maxResults, (Map<String, dynamic> item) {
      final String rawTitle = _text(
        _ciGet(item, const <String>[
          'Title',
          'title',
          'QuestionTitle',
          'question_title',
          'name',
        ]),
      );
      final String snippet = _text(
        _ciGet(item, const <String>[
          'ContentText',
          'content_text',
          'Content',
          'content',
          'Snippet',
          'snippet',
          'Abstract',
          'abstract',
          'summary',
        ]),
      );
      if (rawTitle.isEmpty && snippet.isEmpty) {
        return const SearchResult(title: '', url: '');
      }
      final String rawUrl = _text(
        _ciGet(item, const <String>[
          'Url',
          'url',
          'Link',
          'link',
          'JumpUrl',
          'jump_url',
        ]),
      );
      final String title = rawTitle.isNotEmpty
          ? rawTitle
          : (snippet.length <= 40 ? snippet : '${snippet.substring(0, 40)}…');
      final String url = rawUrl.isNotEmpty ? rawUrl : 'https://www.zhihu.com';
      final String? siteName =
          _textOrNull(
            _ciGet(item, const <String>[
              'SiteName',
              'site_name',
              'Source',
              'source',
              'AuthorName',
              'author_name',
            ]),
          ) ??
          (zhihuOnly ? '知乎' : null);
      final String? date = _textOrNull(
        _ciGet(item, const <String>[
          'EditTime',
          'edit_time',
          'PublishedAt',
          'published_at',
          'CreatedTime',
          'created_time',
          'Date',
          'date',
        ]),
      );
      return SearchResult(
        title: title,
        url: url,
        snippet: snippet,
        siteName: siteName,
        publishedDate: date,
        engineTag: engineTag,
      );
    });
  }

  static Object? _ciGet(Map<String, dynamic> map, List<String> candidates) {
    for (final String key in candidates) {
      if (map.containsKey(key) && map[key] != null) return map[key];
    }
    final Map<String, Object?> lowerMap = <String, Object?>{
      for (final MapEntry<String, dynamic> entry in map.entries)
        entry.key.toLowerCase(): entry.value,
    };
    for (final String key in candidates) {
      final Object? val = lowerMap[key.toLowerCase()];
      if (val != null) return val;
    }
    return null;
  }
}

/// Keenable search engine (`/v1/search` with API key, `/v1/search/public` without key).
class KeenableSearchEngine extends SearchEngine {
  const KeenableSearchEngine({this.clientTitle = 'MChatOpen'});

  final String clientTitle;

  @override
  String get id => SearchEngines.keenable;

  @override
  String? configError(SearchConfig config) => null;

  @override
  SearchRequest buildRequest({
    required SearchConfig config,
    required String query,
    required int maxResults,
  }) {
    final String key = config.keyOf(SearchEngines.keenable);
    final bool hasKey = key.isNotEmpty;
    final String url = hasKey
        ? SearchEngines.keenableSearchEndpoint
        : SearchEngines.keenablePublicSearchEndpoint;
    return SearchRequest(
      url: url,
      headers: <String, String>{
        'Content-Type': 'application/json',
        'X-Keenable-Title': clientTitle,
        if (hasKey) 'X-API-Key': key,
        if (hasKey) 'Authorization': 'Bearer $key',
      },
      body: <String, dynamic>{
        'query': query,
        'limit': maxResults,
        'max_results': maxResults,
      },
    );
  }

  @override
  List<SearchResult> parse(String body, {required int maxResults}) {
    final Map<String, dynamic>? root = _decodeMap(body);
    if (root == null) return const <SearchResult>[];
    final Map<String, dynamic>? data = _asMap(root['data']);
    final List<Map<String, dynamic>>? values =
        _asList(root['results']) ??
        _asList(data?['results']) ??
        _asList(root['items']) ??
        _asList(root['data']);
    return _collect(values, maxResults, (Map<String, dynamic> item) {
      final String title = _text(item['title']).isNotEmpty
          ? _text(item['title'])
          : _text(item['name']);
      final String url = _text(item['url']).isNotEmpty
          ? _text(item['url'])
          : _text(item['link']);
      final String snippet = _text(item['snippet']).isNotEmpty
          ? _text(item['snippet'])
          : (_text(item['content']).isNotEmpty
                ? _text(item['content'])
                : _text(item['description']));
      final String? siteName =
          _textOrNull(item['siteName']) ??
          _textOrNull(item['site_name']) ??
          _textOrNull(item['domain']);
      final String? date =
          _textOrNull(item['publishedDate']) ??
          _textOrNull(item['published_date']) ??
          _textOrNull(item['date']);
      return SearchResult(
        title: title,
        url: url,
        snippet: snippet,
        siteName: siteName,
        publishedDate: date,
        engineTag: 'Keenable',
      );
    });
  }
}

/// Keenable Markdown page reader client (`/v1/fetch` & `/v1/fetch/public`).
class KeenableFetchClient {
  KeenableFetchClient._();

  static const int maxContentChars = 7000;

  static Future<WebPageRead?> fetch(
    String url, {
    String apiKey = '',
    String clientTitle = 'MChatOpen',
    http.Client? client,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final String cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return null;
    final bool ownClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String trimmedKey = apiKey.trim();
      final String endpoint = trimmedKey.isNotEmpty
          ? SearchEngines.keenableFetchEndpoint
          : SearchEngines.keenablePublicFetchEndpoint;
      final http.Response resp = await httpClient
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'X-Keenable-Title': clientTitle,
              if (trimmedKey.isNotEmpty) 'X-API-Key': trimmedKey,
              if (trimmedKey.isNotEmpty) 'Authorization': 'Bearer $trimmedKey',
            },
            body: utf8.encode(jsonEncode(<String, dynamic>{'url': cleanUrl})),
          )
          .timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final String bodyText = utf8.decode(resp.bodyBytes, allowMalformed: true);
      final Map<String, dynamic>? root = _decodeMap(bodyText);
      if (root == null) return null;
      final Map<String, dynamic>? data = _asMap(root['data']);
      final String rawContent = _firstNonEmpty(<String>[
        _text(root['markdown']),
        _text(root['content']),
        _text(root['text']),
        _text(data?['markdown']),
        _text(data?['content']),
        _text(data?['text']),
      ]);
      if (rawContent.isEmpty) return null;
      final String title = _firstNonEmpty(<String>[
        _text(root['title']),
        _text(data?['title']),
        domainOf(cleanUrl),
      ]);
      final String clipped = rawContent.length > maxContentChars
          ? '${rawContent.substring(0, maxContentChars)}\n...(已截断)'
          : rawContent;
      return WebPageRead(
        url: cleanUrl,
        title: title,
        content: clipped,
        fromCloud: true,
      );
    } catch (_) {
      return null;
    } finally {
      if (ownClient) httpClient.close();
    }
  }

  static String _firstNonEmpty(List<String> items) {
    for (final String s in items) {
      if (s.trim().isNotEmpty) return s.trim();
    }
    return '';
  }
}

/// Bocha search engine.
class BochaSearchEngine extends SearchEngine {
  const BochaSearchEngine();

  @override
  String get id => SearchEngines.bocha;

  @override
  String? configError(SearchConfig config) {
    if (config.keyOf(id).isEmpty) return '博查 Bocha 未填写 API Key';
    return null;
  }

  @override
  SearchRequest buildRequest({
    required SearchConfig config,
    required String query,
    required int maxResults,
  }) {
    return SearchRequest(
      url: SearchEngines.bochaEndpoint,
      headers: <String, String>{'Authorization': 'Bearer ${config.keyOf(id)}'},
      body: <String, dynamic>{
        'query': query,
        'freshness': 'noLimit',
        'summary': true,
        'count': maxResults,
      },
    );
  }

  @override
  List<SearchResult> parse(String body, {required int maxResults}) {
    final Map<String, dynamic>? root = _decodeMap(body);
    if (root == null) return const <SearchResult>[];
    final Map<String, dynamic>? data = _asMap(root['data']);
    final Map<String, dynamic>? pages = _asMap(data?['webPages']);
    final List<Map<String, dynamic>>? values =
        _asList(pages?['value']) ?? _asList(root['webPages']);
    return _collect(values, maxResults, (Map<String, dynamic> item) {
      final String summary = _text(item['summary']);
      final String snippet = _text(item['snippet']);
      return SearchResult(
        title: _text(item['name']).isEmpty
            ? _text(item['title'])
            : _text(item['name']),
        url: _text(item['url']),
        snippet: summary.isNotEmpty ? summary : snippet,
        siteName: _textOrNull(item['siteName']),
        publishedDate: _textOrNull(item['datePublished']),
        engineTag: 'Bocha',
      );
    });
  }
}

/// Tavily search engine.
class TavilySearchEngine extends SearchEngine {
  const TavilySearchEngine();

  @override
  String get id => SearchEngines.tavily;

  @override
  String? configError(SearchConfig config) {
    if (config.keyOf(id).isEmpty) return 'Tavily 未填写 API Key';
    return null;
  }

  @override
  SearchRequest buildRequest({
    required SearchConfig config,
    required String query,
    required int maxResults,
  }) {
    return SearchRequest(
      url: SearchEngines.tavilyEndpoint,
      body: <String, dynamic>{
        'api_key': config.keyOf(id),
        'query': query,
        'max_results': maxResults,
        'search_depth': 'basic',
        'include_answer': false,
      },
    );
  }

  @override
  List<SearchResult> parse(String body, {required int maxResults}) {
    final Map<String, dynamic>? root = _decodeMap(body);
    if (root == null) return const <SearchResult>[];
    final List<Map<String, dynamic>>? values = _asList(root['results']);
    return _collect(values, maxResults, (Map<String, dynamic> item) {
      return SearchResult(
        title: _text(item['title']),
        url: _text(item['url']),
        snippet: _text(item['content']),
        publishedDate: _textOrNull(item['published_date']),
        engineTag: 'Tavily',
      );
    });
  }
}

/// Custom / SearXNG engine.
class CustomSearchEngine extends SearchEngine {
  const CustomSearchEngine();

  @override
  String get id => SearchEngines.custom;

  @override
  String? configError(SearchConfig config) {
    if (config.customBaseUrl.trim().isEmpty) return '自定义引擎未填写接口地址';
    return null;
  }

  @override
  SearchRequest buildRequest({
    required SearchConfig config,
    required String query,
    required int maxResults,
  }) {
    final String base = config.customBaseUrl.trim();
    final String key = config.keyOf(id);
    final Uri uri = Uri.parse(base);
    final Map<String, String> params = <String, String>{
      ...uri.queryParameters,
      'q': query,
      'format': 'json',
      'safesearch': '0',
    };
    return SearchRequest(
      url: uri.replace(queryParameters: params).toString(),
      headers: <String, String>{
        if (key.isNotEmpty) 'Authorization': 'Bearer $key',
      },
    );
  }

  @override
  List<SearchResult> parse(String body, {required int maxResults}) {
    final Map<String, dynamic>? root = _decodeMap(body);
    if (root == null) return const <SearchResult>[];
    final List<Map<String, dynamic>>? values =
        _asList(root['results']) ?? _asList(root['organic']);
    return _collect(values, maxResults, (Map<String, dynamic> item) {
      return SearchResult(
        title: _text(item['title']),
        url: _text(item['url']),
        snippet: _text(item['content']).isEmpty
            ? _text(item['snippet'])
            : _text(item['content']),
        siteName: _textOrNull(item['engine']) ?? _textOrNull(item['source']),
        publishedDate:
            _textOrNull(item['publishedDate']) ?? _textOrNull(item['date']),
        engineTag: 'Custom',
      );
    });
  }
}

SearchEngine engineFor(String id) {
  switch (id) {
    case SearchEngines.zhihu:
      return const ZhihuSearchEngine();
    case SearchEngines.keenable:
      return const KeenableSearchEngine();
    case SearchEngines.bocha:
      return const BochaSearchEngine();
    case SearchEngines.tavily:
      return const TavilySearchEngine();
    case SearchEngines.custom:
      return const CustomSearchEngine();
    default:
      return const KeenableSearchEngine();
  }
}

List<SearchResult> _collect(
  List<Map<String, dynamic>>? items,
  int maxResults,
  SearchResult Function(Map<String, dynamic> item) build,
) {
  final List<SearchResult> list = <SearchResult>[];
  if (items == null) return list;
  for (final Map<String, dynamic> item in items) {
    if (list.length >= maxResults) break;
    final SearchResult result = build(item);
    if (result.isUsable) list.add(result);
  }
  return list;
}

Map<String, dynamic>? _decodeMap(String body) {
  final String text = body.trim();
  if (text.isEmpty) return null;
  try {
    return _asMap(jsonDecode(text));
  } on FormatException {
    return null;
  }
}

Map<String, dynamic>? _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map(
      (Object? k, Object? v) => MapEntry<String, dynamic>('$k', v),
    );
  }
  return null;
}

List<Map<String, dynamic>>? _asList(Object? value) {
  if (value is! List) return null;
  final List<Map<String, dynamic>> list = <Map<String, dynamic>>[];
  for (final Object? item in value) {
    final Map<String, dynamic>? map = _asMap(item);
    if (map != null) list.add(map);
  }
  return list;
}

String _text(Object? value) {
  if (value is String) return value.trim();
  if (value == null) return '';
  return '$value'.trim();
}

String? _textOrNull(Object? value) {
  final String text = _text(value);
  return text.isEmpty ? null : text;
}
