import 'package:flutter/material.dart' hide SearchBar;
import 'package:flutter_test/flutter_test.dart';
import 'package:vsd/presentation/_reusable_components/pulldown_button.dart';
import 'package:vsd/presentation/chart/multi_chart_controller.dart';
import 'package:vsd/presentation/statistics_table/statistics_table.dart';
import 'package:vsd_core/vsd_core.dart';

void main() {
  late Process process;

  setUpAll(() async {
    final dm = DataManager();
    await dm.loadStatistics();
    await dm.loadFromFile('test/test_data/statmon76637.out');
    process = dm.allProcesses.first;
  });

  testWidgets('says how many statistics "Hide statistics with no data" hides', (
    tester,
  ) async {
    final noData = process.type.statistics.where((s) => !(process.statisticData[s.name]?.hasData ?? false)).length;
    // The fixture must have some statistics with no data to hide.
    expect(noData, greaterThan(0));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 900,
            height: 400,
            child: StatisticsTable(
              selectedProcess: process,
              multiChart: MultiChartController(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final banner = find.byKey(const ValueKey('hiddenDataBanner'));
    expect(banner, findsNothing);

    await tester.tap(find.byType(CustomPulldownButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide statistics with no data'));
    await tester.pumpAndSettle();

    expect(banner, findsOneWidget);
    final noun = noData == 1 ? 'statistic' : 'statistics';
    expect(find.text('$noData $noun with no data hidden'), findsOneWidget);

    await tester.tap(find.text('Show all'));
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
  });
}
