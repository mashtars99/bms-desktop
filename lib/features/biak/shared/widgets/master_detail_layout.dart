import 'package:flutter/material.dart';
import 'package:multi_split_view/multi_split_view.dart';

import '../../../../core/theme/app_colors.dart';

class MasterDetailLayout extends StatefulWidget {
  const MasterDetailLayout({
    super.key,
    required this.listPanel,
    required this.detailPanel,
    this.actions,
  });

  /// The widget to display in the left (master) panel.
  final Widget listPanel;

  /// The widget to display in the right (detail) panel.
  final Widget detailPanel;

  /// Action widgets (e.g. transaction menu) for the top bar.
  final Widget? actions;

  @override
  State<MasterDetailLayout> createState() => _MasterDetailLayoutState();
}

class _MasterDetailLayoutState extends State<MasterDetailLayout> {
  late final MultiSplitViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MultiSplitViewController(
      areas: [
        Area(data: 'list', flex: 1, min: 1, max: 2),
        Area(data: 'detail', flex: 4, min: 3),
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiSplitViewTheme(
      data: MultiSplitViewThemeData(
        dividerPainter: DividerPainters.grooved1(
          color: Colors.grey.shade300,
          highlightedColor: AppColors.primary,
          thickness: 1,
          highlightedThickness: 3,
          size: 40,
          highlightedSize: 40,
        ),
      ),
      child: Container(
        color: AppColors.background,
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
        child: MultiSplitView(
          controller: _controller,
          builder: (context, area) {
            if (area.data == 'list') {
              return Container(
                margin: const EdgeInsets.all(5),
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withAlpha(100),
                      spreadRadius: 1,
                      blurRadius: 2,
                      offset: const Offset(2, 2),
                    ),
                  ],
                ),
                child: widget.listPanel,
              );
            }
            return Column(
              children: [
                if (widget.actions != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 4,
                    ),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: widget.actions,
                    ),
                  ),
                Expanded(child: widget.detailPanel),
              ],
            );
          },
        ),
      ),
    );
  }
}
