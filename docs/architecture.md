# MChat Open Architecture

MChat Open adopts a decoupled **Monorepo** structure: three zero-bloat, independently testable Dart/Flutter packages power a local-first reference client (`apps/mchat_open`).

## Module Boundaries

1. **`packages/agentic_web_search` (Pure Dart)**
   - Exposes `SearchConfig`, `SearchEngines`, `SearchService`, and `AgenticWebResearch`.
   - Enforces explicit UTF-8 byte decoding (`utf8.decode(resp.bodyBytes, allowMalformed: true)`) to prevent CJK mojibake on endpoints omitting `charset=utf-8`.
   - Supports concurrent dual-source routing (`zhihu` + `keenable`) with URL deduplication and `WebPhase` streaming callbacks.

2. **`packages/pragmatic_sticker_engine` (Pure Dart)**
   - Exposes `StickerFrequency`, `StickerProfile`, `StickerSocialTracker`, and `PragmaticStickerPlanner`.
   - Replaces rigid round cooldowns with social rhythm tracking (`recentAiIds`, `recentUserIds`, `burstCount`) and 0ms fast bypass for long technical messages or web searches.
   - Emits real-time `StickerDiagnostic` snapshots to listeners without polling.

3. **`packages/seamless_panel_dock` (Flutter UI)**
   - Exposes `SeamlessPanelDock`, `ReorderableSlotGrid<T>`, and `TopFadeScrollContainer`.
   - Coordinates keyboard height and bottom tray expansion smoothly without layout jumps, supporting bidirectional vertical drag and a pinned leading `+` slot.

4. **`apps/mchat_open` (Flutter Reference App)**
   - Editorial Slate + Indigo `#4F46E5` original design system (`OpenTheme`).
   - Local JSON persistence (`OpenStorage`) for conversations, 3-layer memory (`coreRule`, `userProfile`, `recentEvent`), and custom stickers.
   - Built-in **Offline Demo Mode** so anyone can inspect dual-source search traces and pragmatic sticker planning without API keys.
