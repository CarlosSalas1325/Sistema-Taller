import 'package:flutter/material.dart';

/// Wraps a [DataTable] (or any widget) with always-visible scrollbars.
/// Provides vertical scrolling always, and optional horizontal scrolling.
/// Uses its own [ScrollController]s so the parent doesn't need to manage them.
class TableScroll extends StatefulWidget {
  const TableScroll({
    super.key,
    required this.table,
    this.horizontalScroll = true,
  });

  final Widget table;
  final bool horizontalScroll;

  @override
  State<TableScroll> createState() => _TableScrollState();
}

class _TableScrollState extends State<TableScroll> {
  final ScrollController _vCtrl = ScrollController();
  final ScrollController _hCtrl = ScrollController();

  @override
  void dispose() {
    _vCtrl.dispose();
    _hCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.horizontalScroll) {
      return Scrollbar(
        controller: _vCtrl,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _vCtrl,
          scrollDirection: Axis.vertical,
          child: widget.table,
        ),
      );
    }

    // LayoutBuilder lets us know the available width so we can force the
    // table to fill it (minWidth). When the table content is wider than the
    // available space it will still scroll horizontally.
    return LayoutBuilder(
      builder: (context, constraints) {
        final minWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;

        return Scrollbar(
          controller: _hCtrl,
          thumbVisibility: true,
          notificationPredicate: (n) => n.depth == 1,
          child: Scrollbar(
            controller: _vCtrl,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _vCtrl,
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                controller: _hCtrl,
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: minWidth),
                  child: widget.table,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

