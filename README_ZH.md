<p align="center">
  <img src="assets/branding/hero-banner.svg" alt="MChat Open 横幅" width="100%" />
</p>

<h1 align="center">MChat Open</h1>

<p align="center">
  <strong>本地优先的移动端 AI 对话工作台 · 并发双源联网溯源 · 语用级表情包调度引擎</strong>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-4F46E5.svg" alt="MIT License" /></a>
  <img src="https://img.shields.io/badge/Flutter-3.x-0EA5E9.svg" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.x-10B981.svg" alt="Dart" />
  <img src="https://img.shields.io/badge/Demo_Mode-免Key离线演示-6366F1.svg" alt="Offline Demo Ready" />
</p>

<p align="center">
  <a href="README.md">English</a> ·
  <a href="docs/architecture.md">架构文档</a> ·
  <a href="docs/media/README_MEDIA_GUIDE.md">录屏指南</a> ·
  <a href="CONTRIBUTING.md">参与贡献</a>
</p>

---

## 为什么选择 MChat Open？

大多数移动端 AI 客户端将核心智能体能力耦合在单一页面代码中，且未填 API Key 就无法直观体验。**MChat Open** 将端侧联网检索、语用级表情包调度与零跳动键盘/面板停靠抽离为 3 个可独立测试与复用的开源子包，并配套提供采用原创 **Editorial Slate** 设计体系与**离线演示模式（Offline Demo Mode）**的参考主应用。

| 核心能力 | 常见套壳客户端 | **MChat Open** |
| :--- | :--- | :--- |
| **离线免 Key 体验** | 未填密钥无法展示核心链路 | **内置离线演示模式**（零网络请求，脚本化跑通全链路） |
| **联网检索与溯源** | 单一接口或强依赖服务端 | **端侧并发双源路由**（知乎 + Keenable）+ 可折叠溯源胶囊 |
| **表情包智能调度** | 关键词硬匹配或死板冷却 | **三模式语用规划器**（`text_only` / `sticker_only` / `text_and_sticker`）+ 社交节奏防复读 |
| **键盘与面板切换** | 焦点切换时页面明显跳动 | **等高无缝停靠 `SeamlessPanelDock`**，支持三段式双向拖拽 |
| **隐私与本地存储** | 依赖云端同步或埋点上报 | **100% 本地 JSON 存储**，无任何遥测与第三方统计 |

---

## Monorepo 结构

| 子包路径 | 层级 | 核心职责 |
| :--- | :--- | :--- |
| [`packages/agentic_web_search`](packages/agentic_web_search/README.md) | Pure Dart | 并发多源检索、强制 UTF-8 字节解码防乱码、正文直读与 `WebPhase` 进度流 |
| [`packages/pragmatic_sticker_engine`](packages/pragmatic_sticker_engine/README.md) | Pure Dart | 前置语用选图规划器、社交节奏追踪器 `StickerSocialTracker` 与实时选图诊断 |
| [`packages/seamless_panel_dock`](packages/seamless_panel_dock/README.md) | Flutter UI | 键盘/底部托盘等高无缝切换、`ReorderableSlotGrid<T>`（含首格 `+` 固定位）与顶部渐隐容器 |
| [`apps/mchat_open`](apps/mchat_open/pubspec.yaml) | Flutter App | 本地优先参考客户端，集成三层本地记忆、代码渐变壁纸与离线演示模式 |

### 最小可编译代码示例

#### 1. `agentic_web_search`
```dart
import 'package:agentic_web_search/agentic_web_search.dart';

Future<void> runSearch() async {
  final research = AgenticWebResearch(search: SearchService());
  final result = await research.run(
    searchConfig: SearchConfig(activeEngine: SearchEngines.keenable),
    userText: 'Flutter 最新渲染架构',
    recentContextLines: const [],
    manualSearch: true,
  );
  print('检索到引用数: ${result.sources.length}');
}
```

#### 2. `pragmatic_sticker_engine`
```dart
import 'package:pragmatic_sticker_engine/pragmatic_sticker_engine.dart';

Future<void> planSticker() async {
  final planner = PragmaticStickerPlanner();
  final decision = await planner.plan(
    frequency: StickerFrequency.normal,
    items: const [StickerProfile(id: 'cheer', label: '加油', meaning: '庆祝进展')],
    conversationContext: '新版本终于顺利跑通了！',
    recentAiIds: const [],
    recentUserIds: const [],
    burstCount: 0,
    completer: (_, _) async => '{"frame":"play","mode":"text_and_sticker","act":"补刀反差","reason":"庆祝","confidence":0.9,"id":"cheer"}',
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
    panelBuilder: (context, isExpanded) => const Center(child: Text('自定义面板')),
  );
}
```

---

## 整体架构

<p align="center">
  <img src="assets/branding/architecture-overview.svg" alt="MChat Open 架构图" width="100%" />
</p>

### 双源联网检索与溯源流水线

```mermaid
flowchart LR
  U[用户输入] --> P[查询词与路由规划器]
  P -->|zhihu| Z[知乎开放平台检索]
  P -->|keenable| K[Keenable 搜索]
  P -->|both| Z & K
  Z & K --> D[URL 去重与 UTF-8 安全解码]
  D --> R[网页正文直读]
  R --> C[可折叠联网溯源胶囊]
```

### 语用级表情包调度链路

```mermaid
flowchart TD
  I[用户消息与上下文] --> B{0ms 规则快筛跳过?}
  B -->|关闭 / 联网中 / 长代码块| T[仅发文本 text_only]
  B -->|进入规划| S[社交节奏与候选集过滤]
  S --> M[前置语用模型决策]
  M -->|sticker_only| SO[纯发表情包 + 单排操作栏]
  M -->|text_and_sticker| TS[文字搭配表情包 + 单排操作栏]
  M -->|text_only| T
  M --> DG[实时更新 StickerDiagnostic]
```

---

## 三步快速启动（无需 API Key）

```bash
cd apps/mchat_open
flutter pub get
flutter run
```

> **提示**：首次启动且未配置任何 API Key 时，点击首页卡片中的 **「进入离线演示模式」**，即可在不联网的情况下完整体验双源检索溯源、`sticker_only` / `text_and_sticker` 调度与实时选图诊断。

---

## 隐私声明与开源协议

- **本地优先**：对话历史、三层记忆与搜索引擎凭据均保存在本地设备，绝无遥测或第三方统计 SDK。
- **开源协议**：基于 [MIT License](LICENSE) 开源发布。
