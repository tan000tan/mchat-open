library;

import 'dart:async';
import 'dart:convert';

import 'models.dart';
import 'service.dart';

/// Pluggable LLM completion callback used by [AgenticWebResearch] for query planning.
typedef LlmPlanCompleter = Future<String> Function(
  String systemPrompt,
  String userInput,
);

/// Result of a single client-side agentic search round.
class WebResearchResult {
  const WebResearchResult({
    this.sources = const <WebSource>[],
    this.pages = const <WebPageRead>[],
    this.queries = const <String>[],
    this.note,
    this.skipped = false,
    this.error,
  });

  final List<WebSource> sources;
  final List<WebPageRead> pages;
  final List<String> queries;
  final String? note;
  final bool skipped;
  final String? error;

  bool get hasContext => sources.isNotEmpty || pages.isNotEmpty;

  String buildContextBlock({DateTime? now}) {
    if (!hasContext) return '';
    final StringBuffer buffer = StringBuffer()
      ..writeln('## 联网检索结果（本轮，来自公开网页）')
      ..writeln('当前时间：${formatChineseNow(now ?? DateTime.now())}。')
      ..writeln(
        '以下是系统刚刚检索到的公开资料。回答时请优先基于这些资料，'
        '在引用到事实的地方标注来源编号（如 [1]、[2]）；'
        '严禁编造未提供的编号或链接；资料不足时如实说明。',
      );
    if (sources.isNotEmpty) {
      buffer.writeln();
      for (int i = 0; i < sources.length; i++) {
        final WebSource source = sources[i];
        buffer.writeln(
          '[${i + 1}] ${source.title} | ${source.sourceLabel} | ${source.url}'
          '${source.publishedDate == null ? '' : ' | ${source.publishedDate}'}'
          '${source.snippet.isEmpty ? '' : ' | ${source.snippet}'}',
        );
      }
    }
    if (pages.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('## 本次直读的网页正文');
      for (final WebPageRead page in pages) {
        buffer.writeln();
        buffer.writeln('《${page.title}》 ${page.url}');
        buffer.writeln(page.content);
      }
    }
    return buffer.toString().trim();
  }
}

/// Pure Dart 3-step client-side agentic web research pipeline:
/// Step A: Direct URL fetch OR LLM JSON query/route planning (with rule fallback)
/// Step B: Smart routing & concurrent dual-source search with dedupe
/// Step C: Deep full-page Markdown read for top results
class AgenticWebResearch {
  AgenticWebResearch({SearchService? search})
    : _search = search ?? SearchService();

  final SearchService _search;

  static const Duration rewriteTimeout = Duration(seconds: 6);
  static const int maxQueryChars = 60;

  static const String autoPlanSystem =
      '你是一个联网检索规划器。请结合用户最新一句话与最近上下文，'
      '判断是否必须依赖实时/外部信息（如最新资讯、股价汇率、天气、'
      '最新软件版本、具体人物近况、客观事实核查、明确要求查找资料）。'
      '纯闲聊、寒暄、翻译、代码改写、写作润色、逻辑推理不需要联网。'
      '只输出严格 JSON，格式：'
      '{"need_search": true, "queries": ["搜索词1", "搜索词2"], "route": "zhihu|keenable|both", "need_deep_read": false}。'
      'route 选择规则：中文社区/生活/经验讨论选 "zhihu"；英文/开源项目/前沿技术文档选 "keenable"；不确定或兼有选 "both"。'
      '不需要联网时输出 {"need_search": false, "queries": [], "route": "both", "need_deep_read": false}。'
      '不要输出 JSON 之外的任何内容。';

  static const String manualPlanSystem =
      '你是搜索规划器。基于用户最新一句话与最近上下文，'
      '提炼 1~2 个精炼的搜索关键词（中文或中英混合，每条不超过 60 个字符），'
      '并判断路由与是否需要深度阅读。只输出严格 JSON：'
      '{"need_search": true, "queries": ["关键词1", "关键词2"], "route": "zhihu|keenable|both", "need_deep_read": true}。'
      '不要输出 JSON 之外的任何内容。';

  Future<WebResearchResult> run({
    required SearchConfig searchConfig,
    required String userText,
    required List<String> recentContextLines,
    required bool manualSearch,
    LlmPlanCompleter? llmCompleter,
    void Function(WebPhase phase, String? detail)? onPhase,
  }) async {
    // Step A-0: Extract URLs directly if enabled
    final List<String> userUrls = searchConfig.enableUrlAutoRead
        ? extractUrls(userText, max: 2)
        : const <String>[];
    final List<WebPageRead> pages = <WebPageRead>[];
    if (userUrls.isNotEmpty) {
      onPhase?.call(WebPhase.reading, userUrls.first);
      final List<WebPageRead?> reads = await Future.wait<WebPageRead?>(
        userUrls.map(
          (String url) => _search.fetchWebPage(url, config: searchConfig),
        ),
      );
      for (final WebPageRead? page in reads) {
        if (page != null) pages.add(page);
      }
      if (pages.isNotEmpty && _isPureUrlRequest(userText, userUrls)) {
        final List<WebSource> urlSources = pages
            .map(
              (WebPageRead p) => WebSource(
                title: p.title,
                url: p.url,
                siteName: p.domain,
                snippet: _clip(p.content, 240),
                engineTag: '已读正文',
              ),
            )
            .toList(growable: false);
        onPhase?.call(WebPhase.done, '已直读 ${pages.length} 个网页');
        return WebResearchResult(
          sources: urlSources,
          pages: pages,
          queries: userUrls,
        );
      }
    }

    // Step A: Intent gating & query planning
    onPhase?.call(WebPhase.rewriting, null);
    final ({
      bool? needSearch,
      List<String> queries,
      String route,
      bool needDeepRead,
    })
    plan = await _plan(
      userText: userText,
      recentContextLines: recentContextLines,
      manualSearch: manualSearch,
      llmCompleter: llmCompleter,
    );

    if (!manualSearch && plan.needSearch == false && pages.isEmpty) {
      onPhase?.call(WebPhase.skipped, null);
      return const WebResearchResult(skipped: true);
    }

    List<String> queries = plan.queries;
    if (queries.isEmpty) {
      if (!manualSearch && pages.isEmpty) {
        onPhase?.call(WebPhase.skipped, null);
        return const WebResearchResult(
          skipped: true,
          note: '智能联网判断超时，已直接回答',
        );
      }
      queries = <String>[_clip(userText, maxQueryChars)];
    }

    // Step B: Smart routing & concurrent search
    onPhase?.call(WebPhase.searching, queries.join(' · '));
    final SearchOutcome outcome = await _search.search(
      config: searchConfig,
      queries: queries,
      route: plan.route,
    );
    List<WebSource> sources = outcome.results
        .map(WebSource.fromResult)
        .toList(growable: false);

    // Step C: Deep read top 2 URLs when needed
    if (plan.needDeepRead && sources.isNotEmpty) {
      final Set<String> alreadyRead = pages
          .map((WebPageRead p) => normalizeUrlForDedupe(p.url))
          .toSet();
      final List<WebSource> candidates = sources
          .where(
            (WebSource s) =>
                !alreadyRead.contains(normalizeUrlForDedupe(s.url)),
          )
          .take(2)
          .toList(growable: false);
      if (candidates.isNotEmpty) {
        onPhase?.call(WebPhase.reading, '深度阅读 ${candidates.length} 篇网页正文…');
        final List<WebPageRead?> deepReads = await Future.wait<WebPageRead?>(
          candidates.map(
            (WebSource s) => _search.fetchWebPage(s.url, config: searchConfig),
          ),
        );
        final Set<String> readUrls = <String>{};
        for (final WebPageRead? page in deepReads) {
          if (page != null) {
            pages.add(page);
            readUrls.add(normalizeUrlForDedupe(page.url));
          }
        }
        if (readUrls.isNotEmpty) {
          sources = sources
              .map(
                (WebSource s) => readUrls.contains(normalizeUrlForDedupe(s.url))
                    ? WebSource(
                        title: s.title,
                        url: s.url,
                        siteName: s.siteName,
                        snippet: s.snippet,
                        publishedDate: s.publishedDate,
                        engineTag: s.engineTag == null
                            ? '已读正文'
                            : '${s.engineTag} · 已读正文',
                      )
                    : s,
              )
              .toList(growable: false);
        }
      }
    }

    if (sources.isEmpty && pages.isEmpty) {
      final String reason =
          outcome.error ??
          (searchConfig.canSearch ? '没有搜索到可用结果' : '联网搜索未配置或超时，已直接回答');
      onPhase?.call(WebPhase.failed, reason);
      return WebResearchResult(
        queries: queries,
        error: reason,
        note: searchConfig.canSearch ? '联网搜索未取到结果，已直接回答' : '联网搜索未配置或超时，已直接回答',
      );
    }

    onPhase?.call(
      WebPhase.done,
      sources.isEmpty ? null : '已参考 ${sources.length} 个来源',
    );
    return WebResearchResult(
      sources: sources,
      pages: pages,
      queries: queries,
      note: outcome.error,
    );
  }

  Future<
    ({bool? needSearch, List<String> queries, String route, bool needDeepRead})
  >
  _plan({
    required String userText,
    required List<String> recentContextLines,
    required bool manualSearch,
    LlmPlanCompleter? llmCompleter,
  }) async {
    if (llmCompleter == null) {
      return (
        needSearch: manualSearch ? true : null,
        queries: manualSearch
            ? <String>[_clip(userText, maxQueryChars)]
            : const <String>[],
        route: inferRouteByRule(userText),
        needDeepRead: inferDeepReadByRule(userText),
      );
    }

    final StringBuffer userInput = StringBuffer()
      ..writeln('当前时间：${formatChineseNow(DateTime.now())}');
    if (recentContextLines.isNotEmpty) {
      userInput.writeln('最近上下文：');
      for (final String line in recentContextLines.take(6)) {
        userInput.writeln(_clip(line, 200));
      }
    }
    userInput
      ..writeln('用户最新一句话：')
      ..writeln(userText.trim());

    try {
      final String raw = await llmCompleter(
        manualSearch ? manualPlanSystem : autoPlanSystem,
        userInput.toString().trim(),
      ).timeout(rewriteTimeout);
      return parsePlan(raw, fallbackText: userText);
    } catch (_) {
      return (
        needSearch: manualSearch ? true : null,
        queries: manualSearch
            ? <String>[_clip(userText, maxQueryChars)]
            : const <String>[],
        route: inferRouteByRule(userText),
        needDeepRead: inferDeepReadByRule(userText),
      );
    }
  }

  static List<String> extractUrls(String text, {int max = 2}) {
    final Iterable<RegExpMatch> matches = RegExp(
      r'https?://[^\s<>"\)\]]+',
      caseSensitive: false,
    ).allMatches(text);
    final List<String> out = <String>[];
    for (final RegExpMatch m in matches) {
      final String url = m.group(0) ?? '';
      if (url.isNotEmpty && !out.contains(url)) {
        out.add(url);
        if (out.length >= max) break;
      }
    }
    return out;
  }

  static bool _isPureUrlRequest(String userText, List<String> urls) {
    String stripped = userText;
    for (final String url in urls) {
      stripped = stripped.replaceAll(url, '');
    }
    stripped = stripped.replaceAll(RegExp(r'\s+'), '').trim();
    return stripped.length <= 24;
  }

  static String inferRouteByRule(String text) {
    final bool hasCjk = RegExp(r'[\u4e00-\u9fff]').hasMatch(text);
    if (!hasCjk) return 'keenable';
    return 'both';
  }

  static bool inferDeepReadByRule(String text) {
    return RegExp(
      r'(详细|对比|评测|教程|原理|源码|文档|总结|怎么|如何|分析|区别)',
    ).hasMatch(text);
  }

  static ({
    bool? needSearch,
    List<String> queries,
    String route,
    bool needDeepRead,
  })
  parsePlan(String raw, {String fallbackText = ''}) {
    final String text = raw.trim();
    final int start = text.indexOf('{');
    final int end = text.lastIndexOf('}');
    if (start < 0 || end <= start) {
      return (
        needSearch: null,
        queries: const <String>[],
        route: inferRouteByRule(fallbackText),
        needDeepRead: inferDeepReadByRule(fallbackText),
      );
    }
    try {
      final Object? decoded = jsonDecode(text.substring(start, end + 1));
      if (decoded is! Map<String, dynamic>) {
        return (
          needSearch: null,
          queries: const <String>[],
          route: inferRouteByRule(fallbackText),
          needDeepRead: inferDeepReadByRule(fallbackText),
        );
      }
      final Object? rawNeedSearch =
          decoded['need_search'] ?? decoded['needSearch'];
      final Object? rawQueries = decoded['queries'];
      final List<String> queries = <String>[];
      if (rawQueries is List) {
        for (final Object? item in rawQueries) {
          if (item is! String) continue;
          final String q = _clip(item.trim(), maxQueryChars);
          if (q.isEmpty || queries.contains(q)) continue;
          queries.add(q);
          if (queries.length >= 3) break;
        }
      }
      final String rawRoute = ((decoded['route'] as String?) ?? '')
          .trim()
          .toLowerCase();
      final String route =
          (rawRoute == 'zhihu' || rawRoute == 'keenable' || rawRoute == 'both')
          ? rawRoute
          : inferRouteByRule(fallbackText);
      final Object? rawDeep =
          decoded['need_deep_read'] ?? decoded['needDeepRead'];
      final bool needDeepRead = rawDeep is bool
          ? rawDeep
          : inferDeepReadByRule(fallbackText);
      return (
        needSearch: rawNeedSearch is bool ? rawNeedSearch : null,
        queries: queries,
        route: route,
        needDeepRead: needDeepRead,
      );
    } on FormatException {
      return (
        needSearch: null,
        queries: const <String>[],
        route: inferRouteByRule(fallbackText),
        needDeepRead: inferDeepReadByRule(fallbackText),
      );
    }
  }
}

String formatChineseNow(DateTime now) {
  const List<String> weekdays = <String>['一', '二', '三', '四', '五', '六', '日'];
  final String weekday = weekdays[(now.weekday - 1).clamp(0, 6)];
  return '${now.year}年${now.month}月${now.day}日 星期$weekday';
}

String _clip(String text, int maxChars) {
  final String trimmed = text.trim();
  if (trimmed.length <= maxChars) return trimmed;
  return trimmed.substring(0, maxChars);
}
