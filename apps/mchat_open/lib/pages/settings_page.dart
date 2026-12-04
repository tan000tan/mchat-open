import 'package:flutter/material.dart';

import '../models/open_models.dart';
import '../state/open_chat_controller.dart';
import '../theme/open_theme.dart';
import 'memory_manage_page.dart';
import 'search_settings_page.dart';
import 'sticker_manage_page.dart';

/// 通用设置页：模型供应商、离线演示模式、渐变壁纸、主题与开源关于信息。
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.controller,
  });

  final OpenChatController controller;

  Future<void> _editProviderDialog(
    BuildContext context,
    ProviderEntry provider,
  ) async {
    final baseUrlCtrl = TextEditingController(text: provider.baseUrl);
    final apiKeyCtrl = TextEditingController(text: provider.apiKey);
    bool obscure = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('配置 ${provider.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'API Base URL',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: baseUrlCtrl,
                decoration: const InputDecoration(
                  hintText: 'https://api.example.com/v1',
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'API Key',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: apiKeyCtrl,
                obscureText: obscure,
                decoration: InputDecoration(
                  hintText: '输入供应商密钥',
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => obscure = !obscure),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                final updatedProviders = controller.config.providers.map((p) {
                  if (p.id != provider.id) return p;
                  return p.copyWith(
                    baseUrl: baseUrlCtrl.text.trim(),
                    apiKey: apiKeyCtrl.text.trim(),
                  );
                }).toList();
                controller.updateConfig(
                  controller.config.copyWith(providers: updatedProviders),
                );
                Navigator.of(ctx).pop();
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    baseUrlCtrl.dispose();
    apiKeyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = OpenTheme.palette(context);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final cfg = controller.config;
        return Scaffold(
          backgroundColor: palette.bg,
          appBar: AppBar(
            title: const Text('设置'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SectionTitle(title: '体验与演示', palette: palette),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border),
                ),
                child: SwitchListTile(
                  title: const Text('离线演示模式（Demo Mode）'),
                  subtitle: const Text('无需 API Key，本地脚本化体验双源检索与表情包调度'),
                  value: cfg.demoMode,
                  onChanged: (v) =>
                      v ? controller.enterDemoMode() : controller.exitDemoMode(),
                ),
              ),
              const SizedBox(height: 20),
              _SectionTitle(title: '外观与壁纸', palette: palette),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('跟随系统')),
                  ButtonSegment(value: ThemeMode.light, label: Text('浅色')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('深色')),
                ],
                selected: {cfg.themeMode},
                onSelectionChanged: (set) => controller.setThemeMode(set.first),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: WallpaperPreset.values.map((preset) {
                  final selected = cfg.wallpaper == preset;
                  return ChoiceChip(
                    label: Text(preset.label),
                    selected: selected,
                    onSelected: (_) => controller.setWallpaperPreset(preset),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              _SectionTitle(title: '模型供应商（OpenAI 兼容协议）', palette: palette),
              const SizedBox(height: 8),
              ...cfg.providers.map((provider) {
                final configured = provider.apiKey.trim().isNotEmpty;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    tileColor: palette.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: palette.border),
                    ),
                    title: Text(provider.name),
                    subtitle: Text(
                      configured ? '已配置 API Key' : '未配置（可在演示模式下免 Key 体验）',
                    ),
                    trailing: const Icon(Icons.tune_rounded),
                    onTap: () => _editProviderDialog(context, provider),
                  ),
                );
              }),
              const SizedBox(height: 12),
              _SectionTitle(title: '核心模块配置', palette: palette),
              const SizedBox(height: 8),
              _NavCard(
                icon: Icons.travel_explore_rounded,
                title: '联网搜索引擎',
                subtitle: '两级独立配置，支持知乎与 Keenable 并发双源',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SearchSettingsPage(controller: controller),
                  ),
                ),
                palette: palette,
              ),
              const SizedBox(height: 10),
              _NavCard(
                icon: Icons.emoji_emotions_outlined,
                title: '表情包与语用引擎',
                subtitle: '频率控制、独立选图模型、排序与选图诊断',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => StickerManagePage(controller: controller),
                  ),
                ),
                palette: palette,
              ),
              const SizedBox(height: 10),
              _NavCard(
                icon: Icons.psychology_alt_outlined,
                title: '三层本地记忆',
                subtitle: '核心规则 / 用户画像 / 近期事件结构化管理',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MemoryManagePage(controller: controller),
                  ),
                ),
                palette: palette,
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '关于 MChat Open',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'MChat Open v1.0.0 · MIT License\n原创 Editorial Slate 设计体系，全本地存储，无遥测上报。',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.palette});

  final String title;
  final OpenPalette palette;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: palette.muted,
      ),
    );
  }
}

class _NavCard extends StatelessWidget {
  const _NavCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.palette,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final OpenPalette palette;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            Icon(icon, color: palette.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: palette.muted),
          ],
        ),
      ),
    );
  }
}
