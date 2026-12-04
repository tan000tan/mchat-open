# agentic_web_search

A lightweight, pure-Dart client-side 3-step agentic web search & dual-source aggregator package.

## Features
- **3-Step Agentic Pipeline (`AgenticWebResearch`)**: Direct URL fetch or LLM JSON intent/route planning -> Concurrent dual-source search & URL deduplication -> Top-N Markdown page reading.
- **Built-in Adapters**:
  - **Zhihu Open Platform (`ZhihuSearchEngine`)**: `global_search` & `zhihu_search`, explicit UTF-8 byte decoding, `Query`/`Count` parameters, PascalCase `Data.Items` parsing, and clear business `Code` error propagation.
  - **Keenable AI (`KeenableSearchEngine` & `KeenableFetchClient`)**: Key-optional `/v1/search/public` & `/v1/fetch/public` endpoints, plus authenticated `/v1/search` & `/v1/fetch`.
  - **Extensible (`SearchEngine`)**: Built-in Bocha, Tavily, and Custom/SearXNG adapters.

## Quick Usage

```dart
import 'package:agentic_web_search/agentic_web_search.dart';

Future<void> main() async {
  final research = AgenticWebResearch();
  final result = await research.run(
    searchConfig: SearchConfig(activeEngine: SearchEngines.keenable),
    userText: 'Flutter Impeller rendering architecture',
    recentContextLines: const [],
    manualSearch: true,
  );
  print(result.buildContextBlock());
}
```
