import 'package:flutter/material.dart' hide SearchBar;
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:pluto_grid/pluto_grid.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:vsd/presentation/_reusable_components/case_insensitive_text_type.dart';
import 'package:vsd/presentation/_reusable_components/pulldown_button.dart';
import 'package:vsd/presentation/_reusable_components/search_bar.dart';
import 'package:vsd/presentation/_reusable_components/tool_icon_button.dart';
import 'package:vsd/presentation/chart/multi_chart_controller.dart';
import 'package:vsd_core/vsd_core.dart';

class StatisticsTable extends StatefulWidget {
  const StatisticsTable({
    required this.selectedProcess,
    required this.multiChart,
    super.key,
    this.onStatisticSelected,
  });

  final Process selectedProcess;
  final MultiChartController multiChart;

  final void Function(int?)? onStatisticSelected;

  @override
  State<StatisticsTable> createState() => _StatisticsTableState();
}

class _StatisticsTableState extends State<StatisticsTable> {
  PlutoGridStateManager? _stateManager;
  final TextEditingController _searchController = TextEditingController();
  int? selectedIndex;
  int? _hoveredRowIndex;
  String searchQuery = '';
  bool hideStatisticsWithNoData = false;

  late final List<PlutoColumn> _columns;
  List<PlutoRow> _rows = const [];

  /// A reference to [statIdx] on the currently selected process.
  SeriesRef _refFor(int statIdx) => SeriesRef(process: widget.selectedProcess, statIndex: statIdx);

  /// Repaints checkbox cells when shared selection changes elsewhere.
  /// Uses the grid notifier instead of setState so the table isn't rebuilt.
  void _onMultiChartChanged() {
    if (mounted) {
      _stateManager?.notifyListeners();
    }
  }

  @override
  void initState() {
    super.initState();
    widget.multiChart.addListener(_onMultiChartChanged);
    _columns = [
      PlutoColumn(
        title: 'Name',
        field: 'name',
        type: CaseInsensitiveTextType(),
        enableColumnDrag: false,
        enableContextMenu: false,
        renderer: _nameRenderer,
      ),
      PlutoColumn(
        title: 'Units',
        field: 'units',
        type: PlutoColumnType.text(),
        enableColumnDrag: false,
        enableContextMenu: false,
        width: 90,
      ),
      PlutoColumn(
        title: 'Min',
        field: 'min',
        type: PlutoColumnType.text(),
        enableColumnDrag: false,
        enableContextMenu: false,
        width: 90,
        textAlign: PlutoColumnTextAlign.right,
      ),
      PlutoColumn(
        title: 'Max',
        field: 'max',
        type: PlutoColumnType.text(),
        enableColumnDrag: false,
        enableContextMenu: false,
        width: 90,
        textAlign: PlutoColumnTextAlign.right,
      ),
      PlutoColumn(
        title: 'Avg',
        field: 'avg',
        type: PlutoColumnType.text(),
        enableColumnDrag: false,
        enableContextMenu: false,
        width: 90,
        textAlign: PlutoColumnTextAlign.right,
      ),
    ];
    _rows = _buildRows();
  }

  @override
  void dispose() {
    widget.multiChart.removeListener(_onMultiChartChanged);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(StatisticsTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.multiChart != oldWidget.multiChart) {
      oldWidget.multiChart.removeListener(_onMultiChartChanged);
      widget.multiChart.addListener(_onMultiChartChanged);
    }
    if (widget.selectedProcess != oldWidget.selectedProcess) {
      selectedIndex = null;
      searchQuery = '';
      _searchController.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _updateGridRows();
        }
      });
    }
  }

  Widget _nameRenderer(PlutoColumnRendererContext ctx) {
    final statIdx = ctx.row.cells['statIdx']!.value as int;
    final statistics = widget.selectedProcess.type.statistics;
    if (statIdx >= statistics.length) {
      return const SizedBox();
    }
    final statistic = statistics[statIdx];
    final ts = widget.selectedProcess.statisticData[statistic.name];
    final hasData = ts?.hasData ?? false;

    if (widget.multiChart.active) {
      final ref = _refFor(statIdx);
      final isPrimary = widget.multiChart.isPrimary(ref);
      final isSecondary = widget.multiChart.isSecondary(ref);
      final seriesColor = widget.multiChart.colorFor(ref);

      return Row(
        children: [
          _axisCheckbox(
            isChecked: isPrimary,
            seriesColor: isPrimary ? seriesColor : null,
            onToggle: () => widget.multiChart.togglePrimary(ref),
          ),
          const SizedBox(width: 4),
          _axisCheckbox(
            isChecked: isSecondary,
            seriesColor: isSecondary ? seriesColor : null,
            onToggle: () => widget.multiChart.toggleSecondary(ref),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              statistic.name,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: TextStyle(
                fontSize: 13,
                fontWeight: hasData ? FontWeight.bold : FontWeight.normal,
                color: seriesColor,
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      statistic.name,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
      style: TextStyle(
        fontSize: 13,
        fontWeight: hasData ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }

  bool _matchesSearch(Statistic statistic) =>
      searchQuery.isEmpty || statistic.name.toLowerCase().contains(searchQuery.toLowerCase());

  bool _hasData(Statistic statistic) => widget.selectedProcess.statisticData[statistic.name]?.hasData ?? false;

  /// How many statistics the search would show but "Hide statistics with no
  /// data" leaves out.
  int get _hiddenCount {
    if (!hideStatisticsWithNoData) {
      return 0;
    }
    return widget.selectedProcess.type.statistics.where((s) => _matchesSearch(s) && !_hasData(s)).length;
  }

  List<PlutoRow> _buildRows() {
    final statistics = widget.selectedProcess.type.statistics;
    return statistics
        .asMap()
        .entries
        .where((entry) => _matchesSearch(entry.value) && (!hideStatisticsWithNoData || _hasData(entry.value)))
        .map((entry) {
          final statisticIndex = entry.key;
          final statistic = entry.value;
          final ts = widget.selectedProcess.statisticData[statistic.name];
          final hasData = ts?.hasData ?? false;
          final minVal = ts?.min;
          final maxVal = ts?.max;
          final avgVal = ts?.average;

          return PlutoRow(
            cells: {
              'statIdx': PlutoCell(value: statisticIndex),
              'name': PlutoCell(value: statistic.name),
              'units': PlutoCell(value: statistic.units),
              'min': PlutoCell(value: (hasData && minVal != null) ? _formatStat(minVal) : ''),
              'max': PlutoCell(value: (hasData && maxVal != null) ? _formatStat(maxVal) : ''),
              'avg': PlutoCell(value: (hasData && avgVal != null) ? _formatStat(avgVal) : ''),
            },
          );
        })
        .toList();
  }

  void _updateGridRows() {
    if (_stateManager == null) {
      return;
    }
    _stateManager!.removeAllRows();
    _rows = _buildRows();
    if (_rows.isNotEmpty) {
      _stateManager!.appendRows(_rows);
    }
    _stateManager!.clearCurrentCell();
    _stateManager!.clearCurrentSelecting();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisAlignment: .center,
            spacing: 8,
            children: [
              multiChartButton(),
              searchBar(),
              threeDotMenu(),
            ],
          ),
        ),
        Divider(height: 1),
        if (hideStatisticsWithNoData) hiddenDataBanner(),
        Expanded(
          child: MouseRegion(
            onHover: (event) {
              final scrollOffset = _stateManager?.scroll.vertical?.offset ?? 0;
              final rowsTopOffset = (_stateManager?.rowsTopOffset ?? 30) + PlutoGridSettings.gridBorderWidth;
              final rowTotalHeight = _stateManager?.rowTotalHeight ?? 26.0;
              final adjustedY = event.localPosition.dy - rowsTopOffset + scrollOffset;
              final rowIdx = adjustedY < 0 ? null : (adjustedY / rowTotalHeight).floor();
              if (rowIdx != _hoveredRowIndex) {
                // Repaint affected rows via the grid notifier rather than
                // rebuilding the whole table (and re-running _buildRows) per frame.
                _hoveredRowIndex = rowIdx;
                _stateManager?.notifyListeners();
              }
            },
            onExit: (_) {
              if (_hoveredRowIndex != null) {
                _hoveredRowIndex = null;
                _stateManager?.notifyListeners();
              }
            },
            child: PlutoGrid(
              columns: _columns,
              rows: _rows,
              mode: PlutoGridMode.selectWithOneTap,
              rowColorCallback: (ctx) {
                final statIdx = ctx.row.cells['statIdx']?.value as int?;
                if (statIdx == selectedIndex) {
                  return const Color(0xFFDCF5FF);
                }
                if (ctx.rowIdx == _hoveredRowIndex) {
                  return Colors.grey.shade100;
                }
                return Colors.white;
              },
              configuration: PlutoGridConfiguration(
                style: PlutoGridStyleConfig(
                  rowHeight: 25,
                  columnHeight: 30,
                  cellTextStyle: const TextStyle(fontSize: 13),
                  columnTextStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  enableCellBorderHorizontal: false,
                  enableCellBorderVertical: false,
                  activatedBorderColor: Colors.transparent,
                  gridBorderColor: Colors.transparent,
                  iconColor: Colors.transparent,
                ),
                columnSize: const PlutoGridColumnSizeConfig(resizeMode: PlutoResizeMode.normal),
                enterKeyAction: PlutoGridEnterKeyAction.toggleEditing,
                tabKeyAction: PlutoGridTabKeyAction.normal,
                enableMoveDownAfterSelecting: true,
                enableMoveHorizontalInEditing: false,
              ),
              onLoaded: (PlutoGridOnLoadedEvent event) {
                _stateManager = event.stateManager;
                event.stateManager.setSelectingMode(PlutoGridSelectingMode.row);
                event.stateManager.setEditing(false);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  event.stateManager.clearCurrentCell();
                  event.stateManager.clearCurrentSelecting();
                });
              },
              onSelected: (PlutoGridOnSelectedEvent event) {
                if (event.row == null) {
                  return;
                }
                final statIdx = event.row!.cells['statIdx']!.value as int;
                setState(() => selectedIndex = statIdx);
                widget.onStatisticSelected?.call(statIdx);
                _stateManager?.clearCurrentCell();
                _stateManager?.clearCurrentSelecting();
              },
            ),
          ),
        ),
      ],
    );
  }

  String _formatStat(num value) {
    if (value > 99999999) {
      return '${value ~/ 1000000}M';
    }
    if (value > 99999) {
      return '${value ~/ 1000}k';
    }
    if (value is double) {
      if (value % 1 == 0) {
        return value.toStringAsFixed(0);
      } else {
        return value.toStringAsFixed(3);
      }
    }
    return value.toString();
  }

  Widget _axisCheckbox({
    required bool isChecked,
    required Color? seriesColor,
    required VoidCallback onToggle,
  }) {
    return GestureDetector(
      onTap: onToggle,
      behavior: HitTestBehavior.opaque,
      child: ShadCheckbox(
        value: isChecked,
        onChanged: (_) => onToggle(),
        color: seriesColor,
        size: 14,
        uncheckedColor: Colors.white,
        checkboxPadding: EdgeInsets.zero,
        decoration: ShadDecoration(
          border: ShadBorder.all(
            color: isChecked ? (seriesColor ?? Colors.grey.shade600) : Colors.grey.shade400,
            radius: BorderRadius.circular(4),
            width: 1,
          ),
        ),
      ),
    );
  }

  Widget searchBar() {
    return Flexible(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SearchBar(
          controller: _searchController,
          hintText: 'Search statistics',
          onChanged: (value) {
            setState(() {
              searchQuery = value;
            });
            _updateGridRows();
          },
        ),
      ),
    );
  }

  Widget multiChartButton() {
    return ToolIconButton(
      icon: FontAwesomeIcons.chartLine,
      tooltip: widget.multiChart.active ? 'Stop MultiChart' : 'Start MultiChart',
      isActive: widget.multiChart.active,
      onTap: () {
        if (widget.multiChart.active) {
          widget.multiChart.reset();
        } else {
          widget.multiChart.active = true;
          if (selectedIndex != null) {
            widget.multiChart.togglePrimary(_refFor(selectedIndex!));
          }
        }
        setState(_updateGridRows);
      },
    );
  }

  Widget threeDotMenu() {
    return CustomPulldownButton(
      icon: Icons.more_horiz,
      items: [
        MacosPulldownMenuItem(
          label: 'Hide statistics with no data',
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                child: hideStatisticsWithNoData ? const Icon(Icons.check, size: 14) : null,
              ),
              const SizedBox(width: 8),
              const Text('Hide statistics with no data'),
            ],
          ),
          onTap: () => _setHideStatisticsWithNoData(!hideStatisticsWithNoData),
        ),
      ],
    );
  }

  void _setHideStatisticsWithNoData(bool hide) {
    setState(() {
      hideStatisticsWithNoData = hide;

      if (hide && selectedIndex != null && !_hasData(widget.selectedProcess.type.statistics[selectedIndex!])) {
        selectedIndex = null;
        widget.onStatisticSelected?.call(null);
      }
    });
    _updateGridRows();
  }

  /// Says that "Hide statistics with no data" is on, and how many rows it
  /// hides, so an empty or short table isn't mistaken for missing data.
  Widget hiddenDataBanner() {
    final count = _hiddenCount;
    final noun = count == 1 ? 'statistic' : 'statistics';
    return Container(
      key: const ValueKey('hiddenDataBanner'),
      color: const Color(0xFFFFF8E1),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Row(
        spacing: 6,
        children: [
          const FaIcon(FontAwesomeIcons.eyeSlash, size: 12, color: Colors.black54),
          Expanded(
            child: Text(
              '$count $noun with no data hidden',
              style: const TextStyle(fontSize: 12, color: Colors.black87),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: () => _setHideStatisticsWithNoData(false),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(0, 22),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(fontSize: 12),
            ),
            child: const Text('Show all'),
          ),
        ],
      ),
    );
  }
}
