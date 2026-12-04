import 'package:flutter/material.dart';

/// Display mode of [SeamlessPanelDock].
enum PanelDockMode { none, keyboard, custom }

/// IM-grade bottom dock that keeps keyboard and custom panel mutually exclusive
/// at matched height without layout jump, featuring a 3-tier draggable top handle
/// (collapsed / half-screen default / expanded).
class SeamlessPanelDock extends StatefulWidget {
  const SeamlessPanelDock({
    super.key,
    required this.mode,
    required this.keyboardHeight,
    required this.panelBuilder,
    this.defaultHeight = 280.0,
    this.expandedHeightFraction = 0.68,
    this.backgroundColor,
    this.borderColor,
    this.handleColor,
    this.onClose,
  });

  final PanelDockMode mode;
  final double keyboardHeight;
  final Widget Function(BuildContext context, bool isExpanded) panelBuilder;
  final double defaultHeight;
  final double expandedHeightFraction;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? handleColor;
  final VoidCallback? onClose;

  @override
  State<SeamlessPanelDock> createState() => _SeamlessPanelDockState();
}

class _SeamlessPanelDockState extends State<SeamlessPanelDock> {
  bool _expanded = false;
  double? _dragHeight;
  double _recordedKbHeight = 0;

  @override
  void didUpdateWidget(covariant SeamlessPanelDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.keyboardHeight > 80) {
      _recordedKbHeight = widget.keyboardHeight;
    }
    if (oldWidget.mode != widget.mode && widget.mode != PanelDockMode.custom) {
      _expanded = false;
      _dragHeight = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final double screenH = mq.size.height;
    final double safeBottom = mq.padding.bottom;
    final double basePanelH = (_recordedKbHeight > 80
            ? _recordedKbHeight
            : widget.defaultHeight)
        .clamp(220.0, screenH * 0.45);
    final double expandedH = (screenH * widget.expandedHeightFraction).clamp(
      basePanelH + 60.0,
      screenH * 0.78,
    );

    final double targetHeight;
    switch (widget.mode) {
      case PanelDockMode.none:
        targetHeight = widget.keyboardHeight > 0
            ? widget.keyboardHeight
            : safeBottom;
      case PanelDockMode.keyboard:
        targetHeight = widget.keyboardHeight > 0
            ? widget.keyboardHeight
            : basePanelH;
      case PanelDockMode.custom:
        targetHeight = _dragHeight ?? (_expanded ? expandedH : basePanelH);
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color bg =
        widget.backgroundColor ??
        (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC));
    final Color border =
        widget.borderColor ??
        (isDark ? const Color(0x1FFFFFFF) : const Color(0x14000000));
    final Color handle =
        widget.handleColor ??
        (isDark ? const Color(0x80FFFFFF) : const Color(0xFFCBD5E1));

    return AnimatedContainer(
      duration: _dragHeight != null
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      height: targetHeight,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: widget.mode == PanelDockMode.custom ? bg : Colors.transparent,
        border: widget.mode == PanelDockMode.custom
            ? Border(top: BorderSide(color: border, width: 0.8))
            : null,
      ),
      child: widget.mode == PanelDockMode.custom
          ? Column(
              children: <Widget>[
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _expanded = !_expanded),
                  onVerticalDragUpdate: (DragUpdateDetails details) {
                    setState(() {
                      final double current =
                          _dragHeight ?? (_expanded ? expandedH : basePanelH);
                      _dragHeight = (current - details.delta.dy).clamp(
                        80.0,
                        expandedH + 40.0,
                      );
                    });
                  },
                  onVerticalDragEnd: (DragEndDetails details) {
                    final double current =
                        _dragHeight ?? (_expanded ? expandedH : basePanelH);
                    final double v = details.primaryVelocity ?? 0;
                    if (v > 450 || current < basePanelH * 0.55) {
                      setState(() {
                        _dragHeight = null;
                        _expanded = false;
                      });
                      widget.onClose?.call();
                      return;
                    }
                    final double mid = (basePanelH + expandedH) / 2;
                    setState(() {
                      _dragHeight = null;
                      _expanded = v < -350 || current >= mid;
                    });
                  },
                  child: SizedBox(
                    height: 24,
                    width: double.infinity,
                    child: Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: handle,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(child: widget.panelBuilder(context, _expanded)),
              ],
            )
          : const SizedBox.shrink(),
    );
  }
}
