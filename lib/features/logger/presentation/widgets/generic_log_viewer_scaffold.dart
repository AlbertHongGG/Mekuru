import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mekuru/core/widgets/immersive_scaffold.dart';
import 'package:mekuru/core/widgets/premium_config_header.dart';
import 'package:mekuru/features/logger/domain/models/deletable_log.dart';
import 'package:mekuru/features/logger/presentation/widgets/glassmorphic_trash_control.dart';

/// 通用日誌檢視器骨架（1:1 對齊 EquityTracker `GenericLogViewerScaffold`）。
class GenericLogViewerScaffold<T extends DeletableLog> extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final List<T> items;
  final bool isLoading;
  final Widget? headerSlot;
  final Widget emptyState;
  final Widget Function(BuildContext context, T item, bool isDragging)
      itemBuilder;
  final Future<void> Function(T item) onDeleteItem;
  final VoidCallback onClearAll;

  const GenericLogViewerScaffold({
    super.key,
    this.title,
    this.subtitle,
    required this.items,
    this.isLoading = false,
    this.headerSlot,
    required this.emptyState,
    required this.itemBuilder,
    required this.onDeleteItem,
    required this.onClearAll,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    return ImmersiveScaffold(
      body: Stack(
        children: [
          CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              if (title != null)
                SliverToBoxAdapter(
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4.0),
                      child: PremiumConfigHeader(
                        title: title!,
                        subtitle: subtitle ?? '',
                      ),
                    ),
                  ),
                )
              else
                const SliverToBoxAdapter(
                  child: SafeArea(
                    bottom: false,
                    child: SizedBox(height: 6.0),
                  ),
                ),
              if (headerSlot != null) SliverToBoxAdapter(child: headerSlot!),
              if (isLoading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Align(
                    alignment: title != null
                        ? const Alignment(0, -0.25)
                        : const Alignment(0, -0.1),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 32.0),
                      child: emptyState,
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.only(
                    left: 16.0,
                    right: 16.0,
                    bottom: 120.0,
                    top: 4.0,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final item = items[index];
                        return LongPressDraggable<T>(
                          data: item,
                          delay: const Duration(milliseconds: 200),
                          feedback: Transform.rotate(
                            angle: -0.026,
                            child: SizedBox(
                              width: screenWidth - 32,
                              child: Material(
                                color: Colors.transparent,
                                child: itemBuilder(context, item, true),
                              ),
                            ),
                          ),
                          childWhenDragging: Opacity(
                            opacity: 0.3,
                            child: itemBuilder(context, item, false),
                          ),
                          child: itemBuilder(context, item, false),
                        );
                      },
                      childCount: items.length,
                    ),
                  ),
                ),
            ],
          ),
          Positioned(
            bottom: 28,
            left: 0,
            right: 0,
            child: Center(
              child: DragTarget<T>(
                onWillAcceptWithDetails: (details) {
                  HapticFeedback.selectionClick();
                  return true;
                },
                onAcceptWithDetails: (details) async {
                  HapticFeedback.mediumImpact();
                  await onDeleteItem(details.data);
                },
                builder: (context, candidateData, rejectedData) {
                  final isHovering = candidateData.isNotEmpty;
                  return GlassmorphicTrashControl(
                    isHovering: isHovering,
                    onTap: onClearAll,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
