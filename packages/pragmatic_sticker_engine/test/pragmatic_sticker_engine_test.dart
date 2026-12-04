import 'package:pragmatic_sticker_engine/pragmatic_sticker_engine.dart';
import 'package:test/test.dart';

void main() {
  group('PragmaticStickerPlanner', () {
    final List<StickerProfile> items = <StickerProfile>[
      const StickerProfile(
        id: 'stk_1',
        label: '大笑猫',
        meaning: '开心大笑',
        filePath: '/tmp/cat.png',
        useCount: 4,
      ),
      const StickerProfile(
        id: 'stk_2',
        label: '疑问',
        meaning: '满头问号',
        filePath: '/tmp/q.png',
        useCount: 0,
      ),
    ];

    test('strips <think> reasoning block and matches by sticker label fallback', () {
      const String raw = '''
<think>Thinking about context and choosing the laughing cat.</think>
```json
{"frame":"play","mode":"text_and_sticker","act":"补刀反差","reason":"很贴合","confidence":0.85,"id":"大笑猫"}
```''';
      final StickerPlanDecision decision =
          PragmaticStickerPlanner.parsePragmaticPlan(
            raw,
            items,
            frequency: StickerFrequency.normal,
          );
      expect(decision.isTextAndSticker, isTrue);
      expect(decision.sticker?.id, 'stk_1');
      expect(decision.act, '补刀反差');
    });

    test('tags [本命常用] and [用户刚才发的图] in catalog prompt', () {
      final String catalog = PragmaticStickerPlanner.buildCatalogPrompt(
        candidates: items,
        recentUserIds: const <String>['stk_2'],
      );
      expect(catalog, contains('[本命常用] 名称: 大笑猫'));
      expect(catalog, contains('[用户刚才发的图] 名称: 疑问'));
    });

    test('applies frequency confidence thresholds (active 0.45 vs rare 0.85)', () {
      const String raw =
          '{"frame":"play","mode":"text_and_sticker","act":"缓和语气","reason":"ok","confidence":0.60,"id":"stk_1"}';
      final StickerPlanDecision active =
          PragmaticStickerPlanner.parsePragmaticPlan(
            raw,
            items,
            frequency: StickerFrequency.active,
          );
      final StickerPlanDecision rare =
          PragmaticStickerPlanner.parsePragmaticPlan(
            raw,
            items,
            frequency: StickerFrequency.rare,
          );
      expect(active.isTextAndSticker, isTrue);
      expect(rare.isTextOnly, isTrue);
    });

    test('updates diagnostic snapshot after plan()', () async {
      final PragmaticStickerPlanner planner = PragmaticStickerPlanner();
      final StickerPlanDecision decision = await planner.plan(
        frequency: StickerFrequency.active,
        items: items,
        conversationContext: 'User: 哈哈牛啊',
        recentAiIds: const <String>[],
        recentUserIds: const <String>[],
        burstCount: 0,
        completer: (_, _) async =>
            '{"frame":"play","mode":"sticker_only","act":"替字表态","reason":"点赞","confidence":0.90,"id":"stk_1"}',
      );
      expect(decision.isStickerOnly, isTrue);
      expect(planner.lastDiagnostic?.matchedLabel, '大笑猫');
      expect(planner.lastDiagnostic?.summary, contains('sticker_only'));
    });

    test('fast-bypass skips long technical prompts and web searches', () {
      expect(
        StickerSocialTracker.shouldFastBypass(
          frequency: StickerFrequency.active,
          hasStickers: true,
          willWebSearch: true,
          userSentSticker: false,
          userText: 'hi',
        ),
        isTrue,
      );
      expect(
        StickerSocialTracker.shouldFastBypass(
          frequency: StickerFrequency.active,
          hasStickers: true,
          willWebSearch: false,
          userSentSticker: false,
          userText: '```dart\nvoid main() {}\n```',
        ),
        isTrue,
      );
    });
  });
}
