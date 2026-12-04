# pragmatic_sticker_engine

A pure-Dart pre-reply pragmatic sticker planner for conversational AI agents.

## Features
- **0ms Fast Bypass**: Skips planning on long technical/code prompts, web search turns, or `off` mode.
- **3 Native Branches**: `text_only`, `sticker_only` (skip main LLM entirely), and `text_and_sticker` (1-line synergy hint, zero catalog pollution).
- **Reasoning-Model Safe**: Strips `<think>...</think>` blocks and Markdown fences before JSON extraction, with ID/label/stem fallback matching.
- **Human Social Rhythm**: Signature `useCount` tagging (`[本命常用]`), separated `recentAiIds` / `recentUserIds` tracking, and 4-tier confidence thresholds.

## Quick Usage

```dart
import 'package:pragmatic_sticker_engine/pragmatic_sticker_engine.dart';

Future<void> main() async {
  final planner = PragmaticStickerPlanner();
  final decision = await planner.plan(
    frequency: StickerFrequency.normal,
    items: const [StickerProfile(id: 's1', label: 'Happy', meaning: 'Cheerful celebration')],
    conversationContext: 'User: Got the build green!',
    recentAiIds: const [],
    recentUserIds: const [],
    burstCount: 0,
    completer: (sys, user) async =>
        '{"frame":"play","mode":"text_and_sticker","act":"补刀反差","reason":"Celebrate","confidence":0.88,"id":"s1"}',
  );
  print(PragmaticStickerPlanner.buildSynergyHint(decision));
}
```
