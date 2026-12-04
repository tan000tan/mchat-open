import 'package:agentic_web_search/agentic_web_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:seamless_panel_dock/seamless_panel_dock.dart';

import '../models/open_models.dart';
import '../state/open_chat_controller.dart';
import '../theme/open_theme.dart';
import 'memory_manage_page.dart';
import 'search_settings_page.dart';
import 'settings_page.dart';
import 'sticker_manage_page.dart';

/// MChat Open 主对话页：Editorial Slate 原创布局、无缝面板停靠、双源溯源与离线演示引导。
class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.controller,
  });

  final OpenChatController controller;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final FocusNode _inputFocus = FocusNode();

  PanelDockMode _panelMode = PanelDockMode.none;
  bool _modelMenuOpen = false;

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendText() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    setState(() => _panelMode = PanelDockMode.none);
    await widget.controller.sendUserText(text);
    _scrollToBottom();
  }

  void _toggleStickerPanel() {
    setState(() {
      if (_panelMode == PanelDockMode.custom) {
        _panelMode = PanelDockMode.none;
      } else {
        _inputFocus.unfocus();
        _panelMode = PanelDockMode.custom;
      }
    });
  }

  void _showModelPickerSheet(BuildContext context, OpenPalette palette) {
    setState(() => _modelMenuOpen = true);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final providers = widget.controller.config.providers;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '选择对话模型',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 12),
                ...providers.expand((p) {
                  return p.models.map((m) {
                    final selected =
                        m.id == widget.controller.config.activeModelId &&
                            p.id == widget.controller.config.activeProviderId;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      leading: Icon(
                        Icons.auto_awesome_rounded,
                        color: selected ? palette.accent : palette.muted,
                      ),
                      title: Text(m.displayName),
                      subtitle: Text('${p.name} · ${m.modelId}'),
                      trailing: selected
                          ? Icon(Icons.check_circle_rounded, color: palette.accent)
                          : null,
                      onTap: () {
                        widget.controller.selectModel(p.id, m.id);
                        Navigator.of(ctx).pop();
                      },
                    );
                  });
                }),
              ],
            ),
          ),
        );
      },
    ).whenComplete(() {
      if (mounted) {
        setState(() => _modelMenuOpen = false);
      }
    });
  }

  BoxDecoration? _buildWallpaperDecoration(
    WallpaperPreset preset,
    bool isDark,
  ) {
    if (preset == WallpaperPreset.none || preset.colors.isEmpty) {
      return null;
    }
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF0F172A)]
            : preset.colors,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = OpenTheme.palette(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final cfg = widget.controller.config;
        final conv = widget.controller.activeConversation;
        final activeModelName = cfg.activeModel?.displayName ?? 'MChat Model';
        final wallpaperDeco = _buildWallpaperDecoration(cfg.wallpaper, isDark);

        return Scaffold(
          backgroundColor: palette.bg,
          resizeToAvoidBottomInset: false,
          drawer: _buildDrawer(context, palette),
          body: Container(
            decoration: wallpaperDeco,
            child: Column(
              children: [
                _buildTransparentTopBar(
                  context,
                  palette,
                  activeModelName,
                  widget.controller.isTemporaryMode,
                ),
                if (widget.controller.webPhase != WebPhase.idle &&
                    widget.controller.webStatusText != null)
                  _buildWebStatusBanner(palette),
                Expanded(
                  child: TopFadeScrollContainer(
                    fadeHeight: 20,
                    child: conv.messages.isEmpty
                        ? _buildEmptyState(context, palette, cfg)
                        : ListView.builder(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                            itemCount: conv.messages.length,
                            itemBuilder: (context, i) => _MessageBubbleCard(
                              message: conv.messages[i],
                              palette: palette,
                            ),
                          ),
                  ),
                ),
                _buildInputCard(context, palette, cfg),
                SeamlessPanelDock(
                  mode: _panelMode,
                  keyboardHeight: keyboardHeight,
                  onClose: () => setState(() => _panelMode = PanelDockMode.none),
                  panelBuilder: (ctx, isExpanded) =>
                      _buildStickerPanel(ctx, palette),
                ),
                SizedBox(
                  height: _panelMode == PanelDockMode.none && keyboardHeight == 0
                      ? MediaQuery.of(context).padding.bottom
                      : 0,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTransparentTopBar(
    BuildContext context,
    OpenPalette palette,
    String modelName,
    bool isTemporary,
  ) {
    return SafeArea(
      bottom: false,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            Builder(
              builder: (ctx) => IconButton(
                tooltip: '打开历史与功能抽屉',
                icon: Icon(Icons.menu_rounded, color: palette.text),
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            ),
            Expanded(
              child: Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => _showModelPickerSheet(context, palette),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surface.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 15,
                          color: palette.accent,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          modelName,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: palette.text,
                          ),
                        ),
                        const SizedBox(width: 4),
                        AnimatedRotation(
                          turns: _modelMenuOpen ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: '新建对话',
              icon: Icon(Icons.edit_square, color: palette.text, size: 21),
              onPressed: () => widget.controller.createNewConversation(),
            ),
            IconButton(
              tooltip: isTemporary ? '退出临时对话' : '开启临时对话',
              icon: Icon(
                isTemporary
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_off_outlined,
                color: isTemporary ? palette.accent : palette.text,
                size: 21,
              ),
              onPressed: () =>
                  widget.controller.toggleTemporaryActiveConversation(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWebStatusBanner(OpenPalette palette) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: palette.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: palette.accent,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.controller.webStatusText ?? '',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: palette.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    OpenPalette palette,
    OpenAppConfig cfg,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
      children: [
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              Icons.forum_rounded,
              color: palette.accent,
              size: 28,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            'MChat Open',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: palette.text,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            cfg.demoMode
                ? '已进入离线演示模式 · 点击下方场景即可免 Key 体验'
                : '开源本地优先对话工作台 · 100% 原创 Editorial Slate 界面',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: palette.muted),
          ),
        ),
        const SizedBox(height: 22),
        if (!cfg.hasConfiguredApi && !cfg.demoMode)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '尚未配置 API Key？立即体验离线演示模式',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '无需填写任何密钥，即可本地运行双源联网检索溯源、表情包语用调度（含纯发图与文字混发）及零延迟面板交互。',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: palette.muted,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => widget.controller.enterDemoMode(),
                    icon: const Icon(Icons.play_circle_outline_rounded),
                    label: const Text('进入离线演示模式'),
                  ),
                ),
              ],
            ),
          ),
        if (cfg.demoMode) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              ActionChip(
                avatar: Icon(Icons.travel_explore_rounded,
                    size: 16, color: palette.accent),
                label: const Text('演示：双源联网溯源'),
                onPressed: () async {
                  await widget.controller.runDemoScenario('web_search');
                  _scrollToBottom();
                },
              ),
              ActionChip(
                avatar: Icon(Icons.emoji_emotions_outlined,
                    size: 16, color: palette.accent),
                label: const Text('演示：仅发表情包'),
                onPressed: () async {
                  await widget.controller.runDemoScenario('sticker_only');
                  _scrollToBottom();
                },
              ),
              ActionChip(
                avatar: Icon(Icons.chat_bubble_outline_rounded,
                    size: 16, color: palette.accent),
                label: const Text('演示：文字+表情混发'),
                onPressed: () async {
                  await widget.controller.runDemoScenario('text_and_sticker');
                  _scrollToBottom();
                },
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildInputCard(
    BuildContext context,
    OpenPalette palette,
    OpenAppConfig cfg,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 6),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _inputCtrl,
                  focusNode: _inputFocus,
                  minLines: 1,
                  maxLines: 5,
                  onTap: () {
                    if (_panelMode != PanelDockMode.none) {
                      setState(() => _panelMode = PanelDockMode.none);
                    }
                  },
                  decoration: const InputDecoration(
                    hintText: '给 MChat 发消息...',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                onPressed: widget.controller.isSending ? null : _sendText,
                icon: const Icon(Icons.arrow_upward_rounded, size: 20),
              ),
            ],
          ),
          Row(
            children: [
              IconButton(
                tooltip: '表情包面板',
                icon: Icon(
                  Icons.emoji_emotions_outlined,
                  color: _panelMode == PanelDockMode.custom
                      ? palette.accent
                      : palette.muted,
                  size: 21,
                ),
                onPressed: _toggleStickerPanel,
              ),
              FilterChip(
                label: const Text('联网', style: TextStyle(fontSize: 12)),
                avatar: Icon(
                  Icons.language_rounded,
                  size: 15,
                  color: widget.controller.webSearchEnabled
                      ? palette.accent
                      : palette.muted,
                ),
                selected: widget.controller.webSearchEnabled,
                onSelected: (_) => widget.controller.toggleWebSearch(),
              ),
              const Spacer(),
              if (cfg.demoMode)
                Text(
                  'Demo Mode',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: palette.accent,
                  ),
                ),
              const SizedBox(width: 8),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStickerPanel(BuildContext context, OpenPalette palette) {
    final stickers = widget.controller.stickers;
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: stickers.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      StickerManagePage(controller: widget.controller),
                ),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                color: palette.field,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_rounded, color: palette.accent, size: 26),
                  const SizedBox(height: 2),
                  Text(
                    '管理',
                    style: TextStyle(fontSize: 11, color: palette.muted),
                  ),
                ],
              ),
            ),
          );
        }

        final sticker = stickers[index - 1];
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            await widget.controller.sendUserSticker(sticker);
            _scrollToBottom();
          },
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: palette.field.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              children: [
                Expanded(
                  child: sticker.assetPath != null
                      ? Image.asset(sticker.assetPath!, fit: BoxFit.contain)
                      : const Icon(Icons.emoji_emotions_outlined),
                ),
                const SizedBox(height: 2),
                Text(
                  sticker.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: palette.muted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDrawer(BuildContext context, OpenPalette palette) {
    final convs = widget.controller.sortedConversations;
    return Drawer(
      backgroundColor: palette.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Icon(Icons.forum_rounded, color: palette.accent),
                  const SizedBox(width: 8),
                  Text(
                    'MChat Open',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: palette.text,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () {
                    widget.controller.createNewConversation();
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('新建对话'),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                itemCount: convs.length,
                itemBuilder: (context, i) {
                  final c = convs[i];
                  final active = c.id == widget.controller.activeConversation.id;
                  return ListTile(
                    selected: active,
                    selectedTileColor: palette.accentSoft,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: Icon(
                      c.pinned
                          ? Icons.push_pin_rounded
                          : Icons.chat_bubble_outline_rounded,
                      size: 18,
                      color: active ? palette.accent : palette.muted,
                    ),
                    title: Text(
                      c.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(
                            c.pinned
                                ? Icons.push_pin_rounded
                                : Icons.push_pin_outlined,
                            size: 17,
                          ),
                          onPressed: () =>
                              widget.controller.togglePinConversation(c.id),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, size: 17),
                          onPressed: () =>
                              widget.controller.deleteConversation(c.id),
                        ),
                      ],
                    ),
                    onTap: () {
                      widget.controller.selectConversation(c.id);
                      Navigator.of(context).pop();
                    },
                  );
                },
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.travel_explore_rounded),
              title: const Text('联网搜索引擎'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        SearchSettingsPage(controller: widget.controller),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.emoji_emotions_outlined),
              title: const Text('表情包调度与管理'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        StickerManagePage(controller: widget.controller),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.psychology_alt_outlined),
              title: const Text('三层本地记忆'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        MemoryManagePage(controller: widget.controller),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('通用设置'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SettingsPage(controller: widget.controller),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubbleCard extends StatefulWidget {
  const _MessageBubbleCard({
    required this.message,
    required this.palette,
  });

  final OpenMessage message;
  final OpenPalette palette;

  @override
  State<_MessageBubbleCard> createState() => _MessageBubbleCardState();
}

class _MessageBubbleCardState extends State<_MessageBubbleCard> {
  bool _sourcesExpanded = false;

  @override
  Widget build(BuildContext context) {
    final msg = widget.message;
    final palette = widget.palette;
    final isUser = msg.role == OpenRole.user;
    final stickerAsset = msg.stickerAsset ?? msg.trailingStickerAsset;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Align(
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.84,
          ),
          child: Column(
            crossAxisAlignment:
                isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              if (!isUser && msg.webSources.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () =>
                        setState(() => _sourcesExpanded = !_sourcesExpanded),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: palette.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.travel_explore_rounded,
                                  size: 14, color: palette.accent),
                              const SizedBox(width: 6),
                              Text(
                                '已参考 ${msg.webSources.length} 条联网溯源',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: palette.accent,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                _sourcesExpanded
                                    ? Icons.expand_less_rounded
                                    : Icons.expand_more_rounded,
                                size: 16,
                                color: palette.muted,
                              ),
                            ],
                          ),
                          if (_sourcesExpanded) ...[
                            const SizedBox(height: 8),
                            ...msg.webSources.asMap().entries.map((entry) {
                              final idx = entry.key + 1;
                              final s = entry.value;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  '[$idx] [${s.engineTag ?? s.sourceLabel}] ${s.title}\n${s.snippet}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.4,
                                    color: palette.muted,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              if (msg.content.trim().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: isUser ? palette.userBubble : palette.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isUser
                          ? palette.accent.withValues(alpha: 0.25)
                          : palette.border,
                    ),
                  ),
                  child: isUser
                      ? Text(
                          msg.content,
                          style: TextStyle(
                            fontSize: 14.5,
                            height: 1.45,
                            color: palette.text,
                          ),
                        )
                      : MarkdownBody(
                          data: msg.content,
                          styleSheet: MarkdownStyleSheet.fromTheme(
                            Theme.of(context),
                          ).copyWith(
                            p: TextStyle(
                              fontSize: 14.5,
                              height: 1.5,
                              color: palette.text,
                            ),
                          ),
                        ),
                ),
              if (stickerAsset != null)
                Padding(
                  padding: EdgeInsets.only(
                    top: msg.content.trim().isNotEmpty ? 6 : 0,
                  ),
                  child: Container(
                    width: 108,
                    height: 108,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: palette.border),
                    ),
                    child: Image.asset(
                      stickerAsset,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              if (!isUser &&
                  (msg.content.trim().isNotEmpty || stickerAsset != null))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    key: ValueKey('action_bar_${msg.id}'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: '复制文本',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.copy_rounded,
                          size: 16,
                          color: palette.muted,
                        ),
                        onPressed: () {
                          final toCopy = msg.content.trim().isNotEmpty
                              ? msg.content
                              : '[表情包]';
                          Clipboard.setData(ClipboardData(text: toCopy));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('已复制到剪贴板'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
