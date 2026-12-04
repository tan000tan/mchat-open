import 'package:flutter/material.dart';

import '../models/open_models.dart';
import '../state/open_chat_controller.dart';
import '../theme/open_theme.dart';

/// 三层记忆管理页：coreRule / userProfile / recentEvent 增删查。
class MemoryManagePage extends StatefulWidget {
  const MemoryManagePage({
    super.key,
    required this.controller,
  });

  final OpenChatController controller;

  @override
  State<MemoryManagePage> createState() => _MemoryManagePageState();
}

class _MemoryManagePageState extends State<MemoryManagePage> {
  MemoryLayer _selectedLayer = MemoryLayer.coreRule;

  String _layerLabel(MemoryLayer layer) {
    switch (layer) {
      case MemoryLayer.coreRule:
        return '核心规则';
      case MemoryLayer.userProfile:
        return '用户画像';
      case MemoryLayer.recentEvent:
        return '近期事件';
    }
  }

  Future<void> _showAddMemoryDialog() async {
    final contentCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('添加${_layerLabel(_selectedLayer)}'),
        content: TextField(
          controller: contentCtrl,
          maxLines: 3,
          decoration: const InputDecoration(hintText: '输入具体记忆内容'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              if (contentCtrl.text.trim().isNotEmpty) {
                widget.controller.addMemory(
                  layer: _selectedLayer,
                  content: contentCtrl.text,
                );
              }
              Navigator.of(ctx).pop();
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
    contentCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = OpenTheme.palette(context);

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final filtered = widget.controller.memories
            .where((m) => m.layer == _selectedLayer)
            .toList();

        return Scaffold(
          backgroundColor: palette.bg,
          appBar: AppBar(
            title: const Text('三层本地记忆'),
            actions: [
              IconButton(
                icon: const Icon(Icons.add_rounded),
                onPressed: _showAddMemoryDialog,
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SegmentedButton<MemoryLayer>(
                  segments: MemoryLayer.values
                      .map(
                        (layer) => ButtonSegment(
                          value: layer,
                          label: Text(_layerLabel(layer)),
                        ),
                      )
                      .toList(),
                  selected: {_selectedLayer},
                  onSelectionChanged: (set) {
                    setState(() => _selectedLayer = set.first);
                  },
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          '暂无${_layerLabel(_selectedLayer)}条目，点击右上角 + 添加',
                          style: TextStyle(color: palette.muted),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final item = filtered[i];
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: palette.border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    item.content,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: palette.text,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 20,
                                  ),
                                  onPressed: () =>
                                      widget.controller.deleteMemory(item.id),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
