# GitHub Launch Kit

Checklist before publishing `MChat Open`:

1. **Repository Settings -> Social Preview**
   - Upload `assets/branding/social-preview.png` (`1280x640`).
2. **Topics**
   - `flutter`, `dart`, `ai-agent`, `local-first`, `mobile-chat`, `web-search`, `monorepo`
3. **Screenshots / Screen Recordings**
   - Follow [README_MEDIA_GUIDE.md](../docs/media/README_MEDIA_GUIDE.md) using **Offline Demo Mode** so zero real keys or personal data appear.
4. **Release Tag**
   - Verify CI green on `flutter analyze` and `flutter test` across all 4 packages before tagging `v1.0.0`.
