# Contributing to MChat Open

Thank you for your interest in contributing to **MChat Open**!

## Monorepo Layout

- `packages/agentic_web_search` — Pure Dart concurrent web search & research pipeline
- `packages/pragmatic_sticker_engine` — Pure Dart pragmatic sticker scheduler
- `packages/seamless_panel_dock` — Flutter keyboard/tray dock & reorderable slot grid
- `apps/mchat_open` — Reference mobile app

## Local Verification

Before opening a pull request, please make sure static analysis and tests pass in every modified package:

```bash
dart analyze && dart test          # inside pure Dart packages
flutter analyze && flutter test    # inside Flutter package / app
```

## Security & Privacy Rules

- Never commit real API keys, tokens, keystores (`*.jks`), or `key.properties`.
- Keep all tests runnable offline without external network calls.
