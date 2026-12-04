import 'package:flutter/material.dart';

/// A square grid with an optional pinned leading slot (e.g. an Add button) that
/// never participates in reordering, while all data items support smooth
/// long-press drag-and-drop reordering.
class ReorderableSlotGrid<T extends Object> extends StatelessWidget {
  const ReorderableSlotGrid({
    super.key,
    required this.items,
    required this.itemBuilder,
    required this.onReorder,
    this.leadingSlot,
    this.crossAxisCount = 4,
    this.spacing = 12.0,
    this.padding = const EdgeInsets.all(16),
    this.shrinkWrap = true,
    this.physics = const NeverScrollableScrollPhysics(),
  });

  final List<T> items;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final void Function(int oldIndex, int newIndex) onReorder;
  final Widget? leadingSlot;
  final int crossAxisCount;
  final double spacing;
  final EdgeInsetsGeometry padding;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    final int offset = leadingSlot != null ? 1 : 0;
    final int total = items.length + offset;

    return GridView.builder(
      shrinkWrap: shrinkWrap,
      physics: physics,
      padding: padding,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: spacing,
        crossAxisSpacing: spacing,
        childAspectRatio: 1.0,
      ),
      itemCount: total,
      itemBuilder: (BuildContext context, int gridIndex) {
        if (leadingSlot != null && gridIndex == 0) {
          return leadingSlot!;
        }
        final int dataIndex = gridIndex - offset;
        final T item = items[dataIndex];
        final Widget tile = itemBuilder(context, item, dataIndex);

        return DragTarget<int>(
          onWillAcceptWithDetails: (DragTargetDetails<int> details) =>
              details.data != dataIndex,
          onAcceptWithDetails: (DragTargetDetails<int> details) {
            onReorder(details.data, dataIndex);
          },
          builder: (
            BuildContext context,
            List<int?> candidateData,
            List<dynamic> rejectedData,
          ) {
            final bool hovered = candidateData.isNotEmpty;
            return LongPressDraggable<int>(
              data: dataIndex,
              feedback: Material(
                color: Colors.transparent,
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Opacity(opacity: 0.9, child: tile),
                ),
              ),
              childWhenDragging: Opacity(opacity: 0.35, child: tile),
              child: AnimatedScale(
                scale: hovered ? 0.92 : 1.0,
                duration: const Duration(milliseconds: 140),
                child: tile,
              ),
            );
          },
        );
      },
    );
  }
}
