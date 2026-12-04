import 'package:agentic_web_search/agentic_web_search.dart';
import 'package:flutter/material.dart';

import '../state/open_chat_controller.dart';
import '../theme/open_theme.dart';
import 'search_engine_detail_page.dart';

/// 一级联网搜索引擎导航页：纯列表导航，零输入框，固定实色不透明顶栏防穿模。
class SearchSettingsPage extends StatelessWidget {
  const SearchSettingsPage({
    super.key,
    required this.controller,
  });

  final OpenChatController controller;

  @override
  Widget build(BuildContext context) {
    final palette = OpenTheme.palette(context);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final searchCfg = controller.config.searchConfig;
        return Scaffold(
          backgroundColor: palette.bg,
          body: Column(
            children: [
              Container(
                color: palette.bg,
                child: SafeArea(
                  bottom: false,
                  child: Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: palette.border, width: 0.8),
                      ),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '联网搜索引擎',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: palette.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ClipRect(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '启用智能体联网搜索',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: palette.text,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '开启后，对话前会自动判定查询词并并发检索外部摘要',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: controller.webSearchEnabled,
                              onChanged: (_) => controller.toggleWebSearch(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        '选择与配置搜索引擎',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...SearchEngines.all.map((meta) {
                        final isActive = searchCfg.activeEngine == meta.id;
                        final isConfigured = meta.id == SearchEngines.smartDual
                            ? (searchCfg.hasZhihuKey ||
                                searchCfg.keyOf(SearchEngines.keenable).isNotEmpty)
                            : (meta.id == SearchEngines.custom
                                ? searchCfg.customBaseUrl.trim().isNotEmpty
                                : searchCfg.keyOf(meta.id).isNotEmpty);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => SearchEngineDetailPage(
                                    controller: controller,
                                    engineMeta: meta,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isActive
                                      ? palette.accent
                                      : palette.border,
                                  width: isActive ? 1.4 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              meta.label,
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                                color: palette.text,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            if (isActive)
                                              _Badge(
                                                label: '使用中',
                                                color: palette.accent,
                                              )
                                            else if (isConfigured)
                                              const _Badge(
                                                label: '已配置',
                                                color: Color(0xFF10B981),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          meta.description,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: palette.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: palette.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
