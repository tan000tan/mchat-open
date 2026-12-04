library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'engines.dart';
import 'models.dart';

/// Aggregated search outcome (non-throwing, never interrupts chat).
class SearchOutcome {
  const SearchOutcome({this.results = const <SearchResult>[], this.error});

  final List<SearchResult> results;
  final String? error;

  bool get hasResults => results.isNotEmpty;
}

/// Concurrent multi-query / dual-source search aggregator.
class SearchService {
  SearchService({
    http.Client Function()? clientFactory,
    this.timeout = const Duration(seconds: 8),
    this.maxSnippetChars = 400,
    this.clientTitle = 'MChatOpen',
  }) : _clientFactory = clientFactory ?? http.Client.new;

  final http.Client Function() _clientFactory;
  final Duration timeout;
  final int maxSnippetChars;
  final String clientTitle;

  static const int maxQueries = 3;

  Future<SearchOutcome> search({
    required SearchConfig config,
    required List<String> queries,
    String route = 'both',
  }) async {
    final List<String> cleaned = _cleanQueries(queries);
    if (cleaned.isEmpty) {
      return const SearchOutcome(error: '没有可用的搜索词');
    }

    if (config.activeEngine == SearchEngines.smartDual) {
      return searchSmartDual(config: config, queries: cleaned, route: route);
    }

    final SearchEngine engine = config.activeEngine == SearchEngines.keenable
        ? KeenableSearchEngine(clientTitle: clientTitle)
        : engineFor(config.activeEngine);
    final String? configErr = engine.configError(config);
    if (configErr != null) {
      return SearchOutcome(error: configErr);
    }

    final List<SearchOutcome> outcomes = await Future.wait<SearchOutcome>(
      cleaned.map(
        (String query) =>
            _runQuery(engine: engine, config: config, query: query),
      ),
    );
    return _mergeOutcomes(outcomes, maxResults: config.maxResults);
  }

  /// Smart dual-source routing (`zhihu` / `keenable` / `both`) with 4s Keenable fallback.
  Future<SearchOutcome> searchSmartDual({
    required SearchConfig config,
    required List<String> queries,
    String route = 'both',
    Duration keenableTimeout = const Duration(seconds: 4),
  }) async {
    final List<String> cleaned = _cleanQueries(queries);
    if (cleaned.isEmpty) {
      return const SearchOutcome(error: '没有可用的搜索词');
    }

    final bool hasZhihu = config.hasZhihuKey;
    final String normalizedRoute = route.trim().toLowerCase();
    final String primaryQuery = cleaned.first;
    final List<Future<SearchOutcome>> tasks = <Future<SearchOutcome>>[];

    if (normalizedRoute == 'zhihu' && hasZhihu) {
      tasks.addAll(
        cleaned.map(
          (String q) => _runQuery(
            engine: const ZhihuSearchEngine(zhihuOnly: false),
            config: config,
            query: q,
          ),
        ),
      );
      tasks.add(
        _runQuery(
          engine: const ZhihuSearchEngine(zhihuOnly: true),
          config: config,
          query: primaryQuery,
        ),
      );
    } else if (normalizedRoute == 'keenable' || !hasZhihu) {
      tasks.addAll(
        cleaned.map(
          (String q) => _runQuery(
            engine: KeenableSearchEngine(clientTitle: clientTitle),
            config: config,
            query: q,
            customTimeout: keenableTimeout,
          ),
        ),
      );
      final List<SearchOutcome> keenableOnly = await Future.wait(tasks);
      final SearchOutcome mergedKeenable = _mergeOutcomes(
        keenableOnly,
        maxResults: config.maxResults,
      );
      if (mergedKeenable.hasResults || !hasZhihu) {
        return mergedKeenable;
      }
      final List<SearchOutcome> zhihuFallback = await Future.wait(
        <Future<SearchOutcome>>[
          _runQuery(
            engine: const ZhihuSearchEngine(zhihuOnly: false),
            config: config,
            query: primaryQuery,
          ),
          _runQuery(
            engine: const ZhihuSearchEngine(zhihuOnly: true),
            config: config,
            query: primaryQuery,
          ),
        ],
      );
      return _mergeOutcomes(zhihuFallback, maxResults: config.maxResults);
    } else {
      tasks.add(
        _runQuery(
          engine: const ZhihuSearchEngine(zhihuOnly: false),
          config: config,
          query: primaryQuery,
        ),
      );
      tasks.add(
        _runQuery(
          engine: const ZhihuSearchEngine(zhihuOnly: true),
          config: config,
          query: primaryQuery,
        ),
      );
      for (final String q in cleaned.take(2)) {
        tasks.add(
          _runQuery(
            engine: KeenableSearchEngine(clientTitle: clientTitle),
            config: config,
            query: q,
            customTimeout: keenableTimeout,
          ),
        );
      }
    }

    final List<SearchOutcome> outcomes = await Future.wait<SearchOutcome>(tasks);
    return _mergeOutcomes(outcomes, maxResults: config.maxResults);
  }

  Future<WebPageRead?> fetchWebPage(
    String url, {
    required SearchConfig config,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final http.Client client = _clientFactory();
    try {
      return await KeenableFetchClient.fetch(
        url,
        apiKey: config.keyOf(SearchEngines.keenable),
        clientTitle: clientTitle,
        client: client,
        timeout: timeout,
      );
    } finally {
      client.close();
    }
  }

  List<String> _cleanQueries(List<String> queries) {
    final List<String> cleaned = <String>[];
    for (final String query in queries) {
      final String text = query.trim();
      if (text.isEmpty || cleaned.contains(text)) continue;
      cleaned.add(text);
      if (cleaned.length >= maxQueries) break;
    }
    return cleaned;
  }

  SearchOutcome _mergeOutcomes(
    List<SearchOutcome> outcomes, {
    required int maxResults,
  }) {
    final List<SearchResult> merged = <SearchResult>[];
    final Set<String> seen = <String>{};
    String? firstError;
    for (final SearchOutcome outcome in outcomes) {
      if (!outcome.hasResults && outcome.error != null && firstError == null) {
        firstError = outcome.error;
      }
      for (final SearchResult result in outcome.results) {
        final String key = normalizeUrlForDedupe(result.url);
        if (key.isEmpty || !seen.add(key)) continue;
        merged.add(
          SearchResult(
            title: result.title,
            url: result.url,
            snippet: _clip(result.snippet, maxSnippetChars),
            siteName: result.siteName,
            publishedDate: result.publishedDate,
            engineTag: result.engineTag,
          ),
        );
        if (merged.length >= maxResults) break;
      }
      if (merged.length >= maxResults) break;
    }

    return SearchOutcome(
      results: merged,
      error: merged.isEmpty ? (firstError ?? '没有搜索到相关结果') : null,
    );
  }

  Future<SearchOutcome> _runQuery({
    required SearchEngine engine,
    required SearchConfig config,
    required String query,
    Duration? customTimeout,
  }) async {
    final SearchRequest request = engine.buildRequest(
      config: config,
      query: query,
      maxResults: config.maxResults,
    );
    final Duration effectiveTimeout = customTimeout ?? timeout;
    final http.Client client = _clientFactory();
    try {
      final Uri uri = Uri.parse(request.url);
      final http.Response response;
      if (request.isPost) {
        response = await client
            .post(
              uri,
              headers: <String, String>{
                ...request.requestHeaders,
                'Connection': 'close',
              },
              body: utf8.encode(request.bodyString),
            )
            .timeout(effectiveTimeout);
      } else {
        response = await client
            .get(
              uri,
              headers: <String, String>{
                ...request.requestHeaders,
                'Connection': 'close',
              },
            )
            .timeout(effectiveTimeout);
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return SearchOutcome(error: httpErrorLabel(response.statusCode));
      }

      final String body = utf8.decode(response.bodyBytes, allowMalformed: true);
      final List<SearchResult> results = engine.parse(
        body,
        maxResults: config.maxResults,
      );
      if (results.isEmpty) {
        final String preview = _sanitizePreview(body);
        return SearchOutcome(
          error:
              '${engine.id} 没有解析到结果 (HTTP ${response.statusCode}'
              '${preview.isEmpty ? '' : ': $preview'})',
        );
      }
      return SearchOutcome(results: results);
    } on SearchException catch (error) {
      return SearchOutcome(error: error.message);
    } on TimeoutException {
      return const SearchOutcome(error: '搜索请求超时（8 秒）');
    } on http.ClientException catch (error) {
      return SearchOutcome(error: '网络断连：${error.message}');
    } catch (error) {
      return SearchOutcome(error: '搜索失败：$error');
    } finally {
      client.close();
    }
  }

  static String _sanitizePreview(String body) {
    String clean = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.isEmpty) return '';
    clean = clean.replaceAll(
      RegExp(r'Bearer\s+[A-Za-z0-9._-]+', caseSensitive: false),
      'Bearer ***',
    );
    if (clean.length > 200) {
      return '${clean.substring(0, 200)}…';
    }
    return clean;
  }
}

String httpErrorLabel(int status) {
  if (status == 401 || status == 403) return '鉴权失败 (HTTP $status)：Key 无效或已过期';
  if (status == 429) return '接口限流 (HTTP 429)：请求太快，请稍后再试';
  if (status == 404) return '接口不存在 (HTTP 404)：地址填错了？';
  if (status >= 500) return '接口服务异常 (HTTP $status)';
  return '请求被拒 (HTTP $status)';
}

String normalizeUrlForDedupe(String url) {
  final Uri? uri = Uri.tryParse(url.trim());
  if (uri == null || uri.host.isEmpty) return url.trim().toLowerCase();
  final String host = uri.host.toLowerCase().replaceFirst(
    RegExp(r'^www\.'),
    '',
  );
  final String path = uri.path.endsWith('/') && uri.path.length > 1
      ? uri.path.substring(0, uri.path.length - 1)
      : uri.path;
  final List<String> keep = <String>[];
  uri.queryParameters.forEach((String key, String value) {
    if (key.startsWith('utm_') ||
        key == 'spm' ||
        key == 'from' ||
        key == 'ref') {
      return;
    }
    keep.add('$key=$value');
  });
  final String query = keep.isEmpty ? '' : '?${keep.join('&')}';
  return '$host$path$query'.toLowerCase();
}

String _clip(String text, int maxChars) {
  final String trimmed = text.trim();
  if (trimmed.length <= maxChars) return trimmed;
  return '${trimmed.substring(0, maxChars)}…';
}
