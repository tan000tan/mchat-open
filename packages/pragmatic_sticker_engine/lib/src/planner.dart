library;

import 'dart:convert';
import 'dart:math' as math;

import 'models.dart';
import 'social_tracker.dart';

/// Pluggable LLM completion callback for [PragmaticStickerPlanner].
typedef StickerLlmCompleter = Future<String> Function(
  String systemPrompt,
  String userContext,
);

/// Pre-reply pragmatic sticker planner supporting reasoning-model `<think>` stripping,
/// signature `[本命常用]` tagging, and `text_only` / `sticker_only` / `text_and_sticker` routing.
class PragmaticStickerPlanner {
  PragmaticStickerPlanner({this.timeout = const Duration(seconds: 20)});

  final Duration timeout;

  StickerDiagnostic? _lastDiagnostic;
  final List<void Function(StickerDiagnostic?)> _listeners =
      <void Function(StickerDiagnostic?)>[];

  StickerDiagnostic? get lastDiagnostic => _lastDiagnostic;

  void addDiagnosticListener(void Function(StickerDiagnostic?) listener) {
    _listeners.add(listener);
  }

  void removeDiagnosticListener(void Function(StickerDiagnostic?) listener) {
    _listeners.remove(listener);
  }

  void recordDiagnostic(StickerDiagnostic diag) {
    _lastDiagnostic = diag;
    for (final void Function(StickerDiagnostic?) cb in List.of(_listeners)) {
      cb(diag);
    }
  }

  /// Builds the 1-line synergy hint injected into the main prompt when `mode == text_and_sticker`.
  static String buildSynergyHint(StickerPlanDecision decision) {
    final StickerProfile? stk = decision.sticker;
    if (stk == null) return '';
    final String desc = stk.effectiveMeaning.replaceAll('\n', ' ').trim();
    return '【本轮表情包协同】你本轮回复会自动附带一张表达「${decision.act}（$desc）」的表情包，请像真人聊天一样让文字简洁自然，不要堆砌过多 emoji 或括号舞台动作戏，也不要在文字里直接复述或描写这张图片的内容。';
  }

  /// Filters candidates (`<= 50` full catalog; `> 50` top 30 by token relevance).
  static List<StickerProfile> selectCandidates(
    List<StickerProfile> items,
    String contextText,
  ) {
    if (items.length <= 50) return items;
    final List<String> tokens = _tokenize(contextText);
    if (tokens.isEmpty) return items.take(30).toList(growable: false);

    final List<({StickerProfile item, double score, int index})> scored =
        <({StickerProfile item, double score, int index})>[];
    for (int i = 0; i < items.length; i++) {
      final StickerProfile item = items[i];
      final String doc = '${item.label} ${item.effectiveMeaning}'.toLowerCase();
      double score = 0;
      for (final String token in tokens) {
        if (doc.contains(token)) {
          score += token.length >= 2 ? 2.0 : 0.8;
        }
      }
      score += math.min(item.useCount, 10) * 0.05;
      scored.add((item: item, score: score, index: i));
    }

    scored.sort((a, b) {
      final int cmp = b.score.compareTo(a.score);
      return cmp != 0 ? cmp : a.index.compareTo(b.index);
    });
    return scored.take(30).map((e) => e.item).toList(growable: false);
  }

  static List<String> _tokenize(String text) {
    final String clean = text.trim().toLowerCase();
    if (clean.isEmpty) return const <String>[];
    final Set<String> out = <String>{};
    for (final Match m in RegExp(r'[a-z0-9]{2,}').allMatches(clean)) {
      out.add(m.group(0)!);
    }
    final String cjk = clean.replaceAll(RegExp(r'[^\u4e00-\u9fff]'), '');
    for (int i = 0; i < cjk.length; i++) {
      out.add(cjk[i]);
      if (i + 1 < cjk.length) out.add(cjk.substring(i, i + 2));
    }
    return out.toList(growable: false);
  }

  /// Tags top signature stickers (`useCount >= 2`) & recently user-sent stickers.
  static String buildCatalogPrompt({
    required List<StickerProfile> candidates,
    required List<String> recentUserIds,
  }) {
    final List<StickerProfile> sortedByUse = List<StickerProfile>.of(candidates)
      ..sort((a, b) => b.useCount.compareTo(a.useCount));
    final Set<String> signatureIds = sortedByUse
        .where((StickerProfile e) => e.useCount >= 2)
        .take(5)
        .map((StickerProfile e) => e.id)
        .toSet();
    final Set<String> userRecentSet = recentUserIds.toSet();

    final StringBuffer buf = StringBuffer();
    for (final StickerProfile item in candidates) {
      final String meaning = item.effectiveMeaning.replaceAll('\n', ' ').trim();
      final List<String> tags = <String>[];
      if (signatureIds.contains(item.id)) tags.add('[本命常用]');
      if (userRecentSet.contains(item.id)) tags.add('[用户刚才发的图]');
      final String prefix = tags.isEmpty ? '' : '${tags.join(' ')} ';
      buf.writeln(
        '- id: "${item.id}" | $prefix名称: ${item.label} | 含义: $meaning',
      );
    }
    return buf.toString().trim();
  }

  static StickerProfile? matchSticker(
    String rawId,
    List<StickerProfile> items,
  ) {
    final String key = rawId.trim();
    if (key.isEmpty) return null;
    for (final StickerProfile item in items) {
      if (item.id == key) return item;
    }
    final String lower = key.toLowerCase();
    for (final StickerProfile item in items) {
      if (item.label.trim().toLowerCase() == lower) return item;
    }
    for (final StickerProfile item in items) {
      if (item.filePath.isEmpty) continue;
      final String base = item.filePath.replaceAll('\\', '/').split('/').last;
      final int dot = base.lastIndexOf('.');
      final String stem = dot > 0 ? base.substring(0, dot) : base;
      if (base.toLowerCase() == lower || stem.toLowerCase() == lower) {
        return item;
      }
    }
    return null;
  }

  static StickerPlanDecision parsePragmaticPlan(
    String raw,
    List<StickerProfile> items, {
    required StickerFrequency frequency,
  }) {
    String cleaned = raw.replaceAll(
      RegExp(r'<think>[\s\S]*?</think>', caseSensitive: false),
      '',
    );
    cleaned = cleaned
        .replaceAll(RegExp(r'```(?:json)?', caseSensitive: false), '')
        .trim();

    final Map<String, dynamic>? json = _extractFirstJsonObject(cleaned);
    if (json == null) {
      return const StickerPlanDecision.textOnly(reason: 'JSON解析失败');
    }

    final String frame = ((json['frame'] as String?) ?? 'play')
        .trim()
        .toLowerCase();
    String mode = ((json['mode'] as String?) ?? 'text_only')
        .trim()
        .toLowerCase();
    final String act = ((json['act'] as String?) ?? '不发').trim();
    final String reason = ((json['reason'] as String?) ?? '').trim();
    final double confidence = (json['confidence'] is num)
        ? (json['confidence'] as num).toDouble().clamp(0.0, 1.0)
        : 0.0;
    final String rawId = ((json['id'] as String?) ?? '').trim();

    if (frame == 'serious' || mode == 'text_only') {
      return StickerPlanDecision.textOnly(
        frame: frame,
        act: act,
        reason: reason,
        confidence: confidence,
      );
    }

    final StickerProfile? matched = matchSticker(rawId, items);
    if (matched == null) {
      return StickerPlanDecision.textOnly(
        frame: frame,
        act: act,
        reason: reason.isEmpty ? '未命中有效表情包' : reason,
        confidence: confidence,
      );
    }

    final double threshold = StickerSocialTracker.confidenceThreshold(
      frequency,
    );
    if (confidence < threshold) {
      return StickerPlanDecision.textOnly(
        frame: frame,
        act: act,
        reason: '置信度 ${confidence.toStringAsFixed(2)} < 阈值 $threshold',
        confidence: confidence,
      );
    }

    if (frequency == StickerFrequency.rare &&
        mode == 'sticker_only' &&
        confidence < 0.92) {
      mode = 'text_and_sticker';
    }
    if (mode != 'sticker_only' && mode != 'text_and_sticker') {
      mode = 'text_and_sticker';
    }

    return StickerPlanDecision(
      frame: frame,
      mode: mode,
      act: act,
      reason: reason,
      confidence: confidence,
      sticker: matched,
    );
  }

  Future<StickerPlanDecision> plan({
    required StickerFrequency frequency,
    required List<StickerProfile> items,
    required String conversationContext,
    required List<String> recentAiIds,
    required List<String> recentUserIds,
    required int burstCount,
    required StickerLlmCompleter completer,
  }) async {
    if (frequency == StickerFrequency.off || items.isEmpty) {
      recordDiagnostic(
        StickerDiagnostic(
          timestamp: DateTime.now(),
          mode: 'text_only',
          act: '跳过',
          confidence: 0,
          elapsedMs: 0,
          summary: '跳过 · 开关关闭或图库为空',
        ),
      );
      return const StickerPlanDecision.textOnly();
    }

    final List<StickerProfile> candidates = selectCandidates(
      items,
      conversationContext,
    );
    final String catalog = buildCatalogPrompt(
      candidates: candidates,
      recentUserIds: recentUserIds,
    );
    final String recentAiNote = recentAiIds.isEmpty
        ? '无'
        : recentAiIds.join(', ');
    final String burstNote = burstCount >= 3
        ? '你已连续发了 $burstCount 轮表情包，请适当收敛、避免刷屏。'
        : (burstCount > 0 ? '当前连续发图计数：$burstCount。' : '');

    final String systemPrompt = '''
你是即时通讯聊天的「前置语用表情包规划器」。请在主回复生成前判断本轮对话氛围并决定是否配图。

## 社交铁律
1. 选图必须服务于「AI 自己这一秒的社交动作与立场」，严禁仅因字面关键词硬凑。
2. 严肃正事、排障或无贴切图时，frame 设为 "serious"，mode 设为 "text_only"。
3. AI 最近 3 轮发过的表情包（避免无意义复读）：$recentAiNote
4. 标记了 [用户刚才发的图] 的表情包：仅当语用动作为“偷图反击/学对方耍宝”时才回发。
5. 标记了 [本命常用] 的图可在语境合适时自然优先选用。$burstNote

## 可用表情包目录
$catalog

## 严格输出格式（仅输出一个 JSON 对象）
{"frame":"play|buffer|serious","mode":"text_only|sticker_only|text_and_sticker","act":"替字表态|补刀反差|缓和语气|接梗反击|偷图玩梗|安慰卖萌|不发","reason":"15字以内说明","confidence":0.85,"id":"表情包ID或空字符串"}''';

    final Stopwatch sw = Stopwatch()..start();
    try {
      final String raw = await completer(
        systemPrompt,
        conversationContext,
      ).timeout(timeout);
      sw.stop();

      final StickerPlanDecision decision = parsePragmaticPlan(
        raw,
        candidates,
        frequency: frequency,
      );
      final String summary = decision.isTextOnly
          ? 'text_only · ${decision.frame} · ${decision.reason.isEmpty ? '判定无需配图' : decision.reason} · ${sw.elapsedMilliseconds}ms'
          : '命中「${decision.sticker!.label}」· ${decision.mode} · ${decision.act} · ${decision.confidence.toStringAsFixed(2)} · ${sw.elapsedMilliseconds}ms';
      recordDiagnostic(
        StickerDiagnostic(
          timestamp: DateTime.now(),
          mode: decision.mode,
          act: decision.act,
          confidence: decision.confidence,
          elapsedMs: sw.elapsedMilliseconds,
          summary: summary,
          matchedLabel: decision.sticker?.label,
        ),
      );
      return decision;
    } catch (_) {
      sw.stop();
      recordDiagnostic(
        StickerDiagnostic(
          timestamp: DateTime.now(),
          mode: 'text_only',
          act: '降级',
          confidence: 0,
          elapsedMs: sw.elapsedMilliseconds,
          summary: '降级 text_only · 请求异常/超时 · ${sw.elapsedMilliseconds}ms',
        ),
      );
      return const StickerPlanDecision.textOnly(reason: '规划超时或异常');
    }
  }

  static Map<String, dynamic>? _extractFirstJsonObject(String text) {
    int depth = 0;
    int start = -1;
    bool inString = false;
    bool escaped = false;
    for (int i = 0; i < text.length; i++) {
      final String ch = text[i];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }
      if (ch == '"') {
        inString = true;
      } else if (ch == '{') {
        if (depth == 0) start = i;
        depth++;
      } else if (ch == '}') {
        if (depth > 0) {
          depth--;
          if (depth == 0 && start >= 0) {
            try {
              final Object? obj = jsonDecode(text.substring(start, i + 1));
              if (obj is Map<String, dynamic>) return obj;
            } catch (_) {}
            start = -1;
          }
        }
      }
    }
    return null;
  }
}
