<p align="center">
  <img src="assets/branding/hero-banner.svg" alt="MChat Open Banner" width="100%" />
</p>

<h1 align="center">MChat Open</h1>

<p align="center">
  <strong>Local-First Mobile AI Chat Workspace · Concurrent Dual-Source Web Search · Pragmatic Sticker Engine</strong>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-4F46E5.svg" alt="MIT License" /></a>
  <img src="https://img.shields.io/badge/Flutter-3.x-0EA5E9.svg" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.x-10B981.svg" alt="Dart" />
  <img src="https://img.shields.io/badge/Demo_Mode-Offline_Ready-6366F1.svg" alt="Offline Demo Ready" />
</p>

<p align="center">
  <a href="README_ZH.md">简体中文</a> ·
  <a href="docs/architecture.md">Architecture</a> ·
  <a href="docs/media/README_MEDIA_GUIDE.md">Media Guide</a> ·
  <a href="CONTRIBUTING.md">Contributing</a>
</p>

---

## Why MChat Open?

Most mobile AI clients lock core agent capabilities inside monolithic UI code or require paid cloud relays before you can even evaluate them. **MChat Open** separates client-side agentic retrieval, pragmatic social sticker scheduling, and zero-jank dock interaction into three standalone, unit-tested packages—paired with a clean **Editorial Slate** reference app featuring a built-in **Offline Demo Mode**.

| Capability | Typical Chat Wrapper | **MChat Open** |
| :--- | :--- | :--- |
| **Offline Evaluation** | Requires live API key on launch | **Built-in Offline Demo Mode** (zero network, scripted scenarios) |
| **Web Search & Citations** | Single endpoint or server-bound | **Client-side dual-source concurrency** (`zhihu` + `keenable`) + collapsible trace |
| **Sticker Scheduling** | Naive keyword match or rigid cooldown | **3-mode pragmatic planner** (`text_only` / `sticker_only` / `text_and_sticker`) + social rhythm |
| **Keyboard / Tray Dock** | Layout jump on focus switch | **Matched-height `SeamlessPanelDock`** with 3-tier draggable handle |
| **Data & Privacy** | Cloud sync or telemetry | **100% local JSON storage**, zero telemetry |

---

## Monorepo Packages

| Package | Layer | Purpose |
| :--- | :--- | :--- |
| [`packages/agentic_web_search`](packages/agentic_web_search/README.md) | Pure Dart | Concurrent multi-engine web search, UTF-8 safe decoding, URL reading & `WebPhase` research pipeline |
| [`packages/pragmatic_sticker_engine`](packages/pragmatic_sticker_engine/README.md) | Pure Dart | Pre-reply pragmatic sticker planner, anti-repeat `StickerSocialTracker` & live `StickerDiagnostic` |
| [`packages/seamless_panel_dock`](packages/seamless_panel_dock/README.md) | Flutter UI | Zero-jank keyboard/tray dock, `ReorderableSlotGrid<T>` with pinned `+` slot & `TopFadeScrollContainer` |
| [`apps/mchat_open`](apps/mchat_open/pubspec.yaml) | Flutter App | Local-first reference client with 3-layer memory, gradient wallpapers & Offline Demo Mode |

### Minimal Usage Snippets

#### 1. `agentic_web_search`
```dart
import 'package:agentic_web_search/agentic_web_search.dart';

Future<void> runSearch() async {
  final research = AgenticWebResearch(search: SearchService());
  final result = await research.run(
    searchConfig: SearchConfig(activeEngine: SearchEngines.keenable),
    userText: 'Latest Flutter rendering architecture',
    recentContextLines: const [],
    manualSearch: true,
  );
  print('Sources: ${result.sources.length}');
}
```

#### 2. `pragmatic_sticker_engine`
```dart
import 'package:pragmatic_sticker_engine/pragmatic_sticker_engine.dart';

Future<void> planSticker() async {
  final planner = PragmaticStickerPlanner();
  final decision = await planner.plan(
    frequency: StickerFrequency.normal,
    items: const [StickerProfile(id: 'cheer', label: 'Cheer', meaning: 'celebrate')],
    conversationContext: 'We shipped the release!',
    recentAiIds: const [],
    recentUserIds: const [],
    burstCount: 0,
    completer: (_, _) async => '{"frame":"play","mode":"text_and_sticker","act":"补刀反差","reason":"celebrate","confidence":0.9,"id":"cheer"}',
  );
  print(decision.mode);
}
```

#### 3. `seamless_panel_dock`
```dart
import 'package:flutter/material.dart';
import 'package:seamless_panel_dock/seamless_panel_dock.dart';

Widget buildDock(double keyboardHeight) {
  return SeamlessPanelDock(
    mode: PanelDockMode.custom,
    keyboardHeight: keyboardHeight,
    panelBuilder: (context, isExpanded) => const Center(child: Text('Tray')),
  );
}
```

---

## Architecture

<p align="center">
  <img src="assets/branding/architecture-overview.svg" alt="MChat Open Architecture" width="100%" />
</p>

### Dual-Source Agentic Web Search Pipeline

```mermaid
flowchart LR
  U[User Query] --> P[Query & Route Planner]
  P -->|zhihu| Z[Zhihu Open API]
  P -->|keenable| K[Keenable Search]
  P -->|both| Z & K
  Z & K --> D[URL Dedupe & UTF-8 Safe Decode]
  D --> R[Deep Page Reader]
  R --> C[Collapsible Citation Capsule]
```

### Pragmatic Sticker Scheduling Pipeline

```mermaid
flowchart TD
  I[User Input + Draft Context] --> B{0ms Fast Bypass?}
  B -->|off / web search / long code| T[text_only]
  B -->|eligible| S[Social Rhythm & Candidate Filter]
  S --> M[Pragmatic LLM Decision]
  M -->|sticker_only| SO[Render Sticker + Single Action Bar]
  M -->|text_and_sticker| TS[Render Text + Sticker + Single Action Bar]
  M -->|text_only| T
  M --> DG[Update StickerDiagnostic]
```

---

## Quickstart (3 Commands, No API Key Required)

```bash
cd apps/mchat_open
flutter pub get
flutter run
```

> **Tip:** On first launch without any API keys configured, tap **"进入离线演示模式"** (*Enter Offline Demo Mode*) on the home screen to test dual-source search traces, `sticker_only` / `text_and_sticker` scheduling, and live diagnostic updates locally.

<!-- TODO(截图): docs/screenshots/，真机界面截图拍摄清单见整改报告 -->

---

## Privacy & License

- **Local-First**: Conversations, 3-layer memories, and search credentials stay on-device. Zero analytics or crash-reporting SDKs.
- **Web Search Data Flow**: Local storage does not mean offline search — when web search is enabled, search queries are sent to the configured external search sources (e.g., Zhihu / Keenable) to retrieve results.
- **License**: Released under the [MIT License](LICENSE).
