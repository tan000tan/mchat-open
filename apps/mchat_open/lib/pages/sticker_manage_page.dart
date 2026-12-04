import 'package:flutter/material.dart';
import 'package:pragmatic_sticker_engine/pragmatic_sticker_engine.dart';
import 'package:seamless_panel_dock/seamless_panel_dock.dart';

import '../models/open_models.dart';
import '../state/open_chat_controller.dart';
import '../theme/open_theme.dart';

/// 表情包调度与资产管理页：频率、选图模型、拖拽排序、最近一次选图诊断。
class StickerManagePage extends StatelessWidget {
  const StickerManagePage({
    super.key,
    required this.controller,
  });

  final OpenChatController controller;

  Future<void> _showAddDialog(BuildContext context) async {
    final labelCtrl = TextEditingController();
    final meaningCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新增自定义表情语义'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: labelCtrl,
              decoration: const InputDecoration(hintText: '情绪标签（如：点赞）'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: meaningCtrl,
              decoration: const InputDecoration(hintText: '适用语境说明'),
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
              controller.addCustomSticker(
                label: labelCtrl.text,
                meaning: meaningCtrl.text,
              );
              Navigator.of(ctx).pop();
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
    labelCtrl.dispose();
    meaningCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = OpenTheme.palette(context);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final cfg = controller.config;
        final diagnostic = controller.stickerPlanner.lastDiagnostic;

        return Scaffold(
          backgroundColor: palette.bg,
          appBar: AppBar(
            title: const Text('表情包与语用引擎'),
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      '智能体发图频率',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<StickerFrequency>(
                      segments: const [
                        ButtonSegment(
                          value: StickerFrequency.off,
                          label: Text('关闭'),
                        ),
                        ButtonSegment(
                          value: StickerFrequency.rare,
                          label: Text('偶尔'),
                        ),
                        ButtonSegment(
                          value: StickerFrequency.normal,
                          label: Text('适中'),
                        ),
                        ButtonSegment(
                          value: StickerFrequency.active,
                          label: Text('活跃'),
                        ),
                      ],
                      selected: {cfg.stickerFrequency},
                      onSelectionChanged: (set) {
                        controller.setStickerFrequency(set.first);
                      },
                    ),
                    const SizedBox(height: 18),
                    Text(
                      '选图决策模型（可选独立轻量模型）',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: cfg.selectorModelId ?? '',
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('跟随当前对话主模型'),
                        ),
                        ...cfg.providers.expand((p) => p.models).map(
                              (m) => DropdownMenuItem(
                                value: m.modelId,
                                child: Text('${m.displayName} (${m.modelId})'),
                              ),
                            ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          controller.setStickerSelectorModel(val);
                        }
                      },
                    ),
                    const SizedBox(height: 22),
                    Text(
                      '表情资产网格（长按拖拽排序，点击 + 新增）',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ReorderableSlotGrid<OpenStickerItem>(
                      items: controller.stickers,
                      crossAxisCount: 4,
                      onReorder: controller.reorderStickers,
                      leadingSlot: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _showAddDialog(context),
                        child: Container(
                          decoration: BoxDecoration(
                            color: palette.field,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: palette.border),
                          ),
                          child: Icon(
                            Icons.add_rounded,
                            size: 28,
                            color: palette.accent,
                          ),
                        ),
                      ),
                      itemBuilder: (context, item, index) {
                        return Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: palette.border),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Expanded(
                                child: item.assetPath != null
                                    ? Image.asset(
                                        item.assetPath!,
                                        fit: BoxFit.contain,
                                      )
                                    : const Icon(Icons.emoji_emotions_outlined),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: palette.text,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border(
                    top: BorderSide(color: palette.border),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '最近一次选图诊断',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      diagnostic == null
                          ? '尚未触发智能体选图（发送消息或运行演示场景后实时更新）'
                          : diagnostic.summary,
                      style: TextStyle(
                        fontSize: 12,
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
