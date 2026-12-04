import 'package:agentic_web_search/agentic_web_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/open_chat_controller.dart';
import '../theme/open_theme.dart';

/// 二级搜索引擎详情页：外部标签输入框、默认密码掩码与一键显隐/粘贴、双源凭据同步。
class SearchEngineDetailPage extends StatefulWidget {
  const SearchEngineDetailPage({
    super.key,
    required this.controller,
    required this.engineMeta,
  });

  final OpenChatController controller;
  final SearchEngineMeta engineMeta;

  @override
  State<SearchEngineDetailPage> createState() => _SearchEngineDetailPageState();
}

class _SearchEngineDetailPageState extends State<SearchEngineDetailPage> {
  late final TextEditingController _zhihuSecretCtrl;
  late final TextEditingController _keenableKeyCtrl;
  late final TextEditingController _singleSecretCtrl;
  late final TextEditingController _customUrlCtrl;

  bool _obscureZhihu = true;
  bool _obscureKeen = true;
  bool _obscureSingle = true;

  @override
  void initState() {
    super.initState();
    final cfg = widget.controller.config.searchConfig;
    _zhihuSecretCtrl = TextEditingController(
      text: cfg.keyOf(SearchEngines.zhihu),
    );
    _keenableKeyCtrl = TextEditingController(
      text: cfg.keyOf(SearchEngines.keenable),
    );
    _singleSecretCtrl = TextEditingController(
      text: cfg.keyOf(widget.engineMeta.id),
    );
    _customUrlCtrl = TextEditingController(text: cfg.customBaseUrl);
  }

  @override
  void dispose() {
    _zhihuSecretCtrl.dispose();
    _keenableKeyCtrl.dispose();
    _singleSecretCtrl.dispose();
    _customUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _save({bool setAsActive = false}) async {
    var next = widget.controller.config.searchConfig;
    if (setAsActive) {
      next = next.copyWith(activeEngine: widget.engineMeta.id);
    }

    if (widget.engineMeta.id == SearchEngines.smartDual) {
      next = next
          .withKey(SearchEngines.zhihu, _zhihuSecretCtrl.text)
          .withKey(SearchEngines.keenable, _keenableKeyCtrl.text);
    } else if (widget.engineMeta.id == SearchEngines.custom) {
      next = next
          .copyWith(customBaseUrl: _customUrlCtrl.text.trim())
          .withKey(SearchEngines.custom, _singleSecretCtrl.text);
    } else {
      next = next.withKey(widget.engineMeta.id, _singleSecretCtrl.text);
    }

    await widget.controller.updateSearchConfig(next);
    if (!mounted) return;
    if (setAsActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已保存并切换为「${widget.engineMeta.label}」'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _pasteInto(TextEditingController target) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      target.text = data.text!.trim();
      await _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = OpenTheme.palette(context);

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isActive =
            widget.controller.config.searchConfig.activeEngine ==
            widget.engineMeta.id;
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
                        Expanded(
                          child: Text(
                            widget.engineMeta.label,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: palette.text,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _save(setAsActive: true),
                          child: Text(isActive ? '当前使用中' : '设为当前引擎'),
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
                        child: Text(
                          widget.engineMeta.description,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: palette.muted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (widget.engineMeta.id == SearchEngines.smartDual) ...[
                        _LabeledSecretField(
                          label: '知乎开放平台 Access Secret（同步至知乎直答）',
                          hint: '输入知乎开放平台密钥',
                          controller: _zhihuSecretCtrl,
                          obscureText: _obscureZhihu,
                          onToggleObscure: () =>
                              setState(() => _obscureZhihu = !_obscureZhihu),
                          onPaste: () => _pasteInto(_zhihuSecretCtrl),
                          onChanged: (_) => _save(),
                        ),
                        const SizedBox(height: 16),
                        _LabeledSecretField(
                          label: 'Keenable API Key（同步至 Keenable）',
                          hint: '可选：留空默认走 Keenable 公开端点',
                          controller: _keenableKeyCtrl,
                          obscureText: _obscureKeen,
                          onToggleObscure: () =>
                              setState(() => _obscureKeen = !_obscureKeen),
                          onPaste: () => _pasteInto(_keenableKeyCtrl),
                          onChanged: (_) => _save(),
                        ),
                      ] else ...[
                        if (widget.engineMeta.id == SearchEngines.custom) ...[
                          _LabeledTextField(
                            label: '自定义搜索接口 URL',
                            hint: widget.engineMeta.baseUrlHint,
                            controller: _customUrlCtrl,
                            onChanged: (_) => _save(),
                          ),
                          const SizedBox(height: 16),
                        ],
                        _LabeledSecretField(
                          label: '${widget.engineMeta.label} 凭据 / API Key',
                          hint: widget.engineMeta.keyHint,
                          controller: _singleSecretCtrl,
                          obscureText: _obscureSingle,
                          onToggleObscure: () =>
                              setState(() => _obscureSingle = !_obscureSingle),
                          onPaste: () => _pasteInto(_singleSecretCtrl),
                          onChanged: (_) => _save(),
                        ),
                      ],
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 46,
                        child: FilledButton(
                          onPressed: () => _save(setAsActive: true),
                          child: const Text('保存并设为当前搜索引擎'),
                        ),
                      ),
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

class _LabeledTextField extends StatelessWidget {
  const _LabeledTextField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = OpenTheme.palette(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: palette.field,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: palette.border),
            ),
          ),
        ),
      ],
    );
  }
}

class _LabeledSecretField extends StatelessWidget {
  const _LabeledSecretField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.obscureText,
    required this.onToggleObscure,
    required this.onPaste,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final bool obscureText;
  final VoidCallback onToggleObscure;
  final VoidCallback onPaste;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = OpenTheme.palette(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: obscureText,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: palette.field,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: palette.border),
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: obscureText ? '显示' : '隐藏',
                  icon: Icon(
                    obscureText
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                  ),
                  onPressed: onToggleObscure,
                ),
                IconButton(
                  tooltip: '粘贴',
                  icon: const Icon(Icons.content_paste_rounded, size: 19),
                  onPressed: onPaste,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
