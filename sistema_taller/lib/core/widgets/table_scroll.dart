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

    // Correct nesting for dual scrollbars on Flutter desktop:
    // Both Scrollbars wrap both ScrollViews.
    // Outer Scrollbar (horizontal) listens at depth == 1 because the
    // horizontal SCS is nested inside the vertical SCS, so its notifications
    // bubble through the vertical SCS and arrive here at depth 1.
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
            child: widget.table,
          ),
        ),
      ),
    );
  }
}

