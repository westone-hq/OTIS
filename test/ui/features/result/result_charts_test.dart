import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/chart_description.dart';
import 'package:vibration_checker/domain/report/chart_peak_annotation.dart';
import 'package:vibration_checker/ui/features/result/result_charts.dart';

import '../../../support/reference_records.dart';

/// 작성: 2026-10-27 10:00:00 · 박건준
/// 수정: 2026-12-08 13:18:00 · Codex
/// 변수: _titles
/// 목적: 결과 화면 그래프 카드 제목과 차례.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
const List<String> _titles = <String>[
  '속도 [m/s] · vel',
  '거리 [m] · pos',
  'X축 진동 [milli-G]',
  'Y축 진동 [milli-G]',
  'Z축 진동 [milli-G]',
  '소음 [dBA]',
];

/// 작성: 2026-10-27 10:00:00 · 박건준
/// 함수: _pump
/// 목적: 그래프 묶음을 스크롤 화면에 띄운다. 폭은 현장 폰 최소 폭(360dp)에
///       화면 여백을 뺀 자리다.
/// 인자: tester — 위젯 시험 도구
///       result — 그릴 측정 결과
Future<void> _pump(WidgetTester tester, MeasurementResult result) async {
  tester.view.physicalSize = const Size(360, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ResultCharts(result: result),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// 작성: 2026-10-27 10:00:00 · 박건준
/// 수정: 2026-12-08 13:18:00 · Codex
/// 함수: main
/// 목적: 속도 · 위치 · 진동 세 축 · 소음 여섯 그래프와 빈 파형 안내를 검사한다.
///       다른 결과로 바뀌면 Peak 값 · 위치 · 접근성 문구도 갱신되는지 확인한다.
///       위치 앞의 `pos` 이름은 화면과 접근성 안내에 함께 나타나야 한다.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
void main() {
  testWidgets('모든 소음 표본이 미측정이면 빈 그래프 대신 기록 없음 안내를 표시한다', (tester) async {
    final reference = assembleRecord(rideReferencePath).result!; // 실측 기준 결과
    final map = reference.toMap(); // 실제 마이크 미허용 결과처럼 만든다.
    map['noiseSeries'] = List<double>.filled(reference.noiseSeries.length, 0);
    map['noiseMax'] = null;
    final result = MeasurementResult.fromMap(map); // 마이크 미허용을 재현한 결과
    await _pump(tester, result);
    expect(find.text('기록된 파형이 없습니다'), findsOneWidget);
    expect(find.text('가로: 시간 [s] · 최대 소음 · 하부층 기준 위치'), findsNothing);
    expect(find.text('속도 [m/s] · vel'), findsOneWidget);
    expect(find.text('거리 [m] · pos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('다른 측정 결과로 바뀌면 Peak 숫자와 거리도 해당 기록으로 갱신된다', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final first = assembleRecord(rideReferencePath).result!;
      final second = first.copyWith(xPtp: 13.2, xPtpPositionM: 21.6);
      final firstLabel = ChartPeakAnnotation.forAxis(
        ReportChartAxes.x,
        first,
      ).single.label;
      await _pump(tester, first);
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(firstLabel))),
        findsOneWidget,
      );
      await _pump(tester, second);
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(firstLabel))),
        findsNothing,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'ptp 13\.2milli-G, pos 21\.6m')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('실측 기록은 속도 · 위치 · 진동 세 축 · 소음 여섯 장을 그린다', (tester) async {
    final result = assembleRecord(rideReferencePath).result!; // 실측 결과
    await _pump(tester, result);

    for (final title in _titles) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    final titles = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data)
        .where((text) => _titles.contains(text))
        .toList();
    expect(titles, _titles, reason: '속도→거리→X→Y→Z→소음 순서를 실제 위젯에서 확인');
    for (final spec in [
      ReportChartAxes.speed,
      ReportChartAxes.position,
      ReportChartAxes.x,
      ReportChartAxes.y,
      ReportChartAxes.z,
      ReportChartAxes.noise,
    ]) {
      final description = ChartDescription.forAxis(spec)!;
      expect(
        find.text(description),
        findsNWidgets(spec.key == 'x' || spec.key == 'y' ? 2 : 1),
      );
    }
    expect(find.text('기록된 파형이 없습니다'), findsNothing);
    expect(find.text('가로: 시간 [s] · ptp: 정속 최대 · Jptp: 가감속 최대'), findsOneWidget);
    expect(find.text('가로: 시간 [s] · 최대 소음 · 하부층 기준 위치'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: '그리다 실패하지 않는다');
  });

  testWidgets('파형이 없는 측정은 카드마다 없다고 적는다', (tester) async {
    final empty = MeasurementResult(
      id: '20261027-100000',
      jobNo: 'J-1',
      siteName: '현장',
      bottomFloor: 1,
      topFloor: 8,
      direction: '상승',
      dateTime: DateTime(2026, 10, 27, 10),
      xSeries: const <double>[],
      ySeries: const <double>[],
      zSeries: const <double>[],
      noiseSeries: const <double>[],
      positionSeries: const <double>[],
      speedSeries: const <double>[],
      accelSeries: const <double>[],
      jerkSeries: const <double>[],
    ); // 시계열을 싣지 않은 결과
    await _pump(tester, empty);

    for (final title in _titles) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('기록된 파형이 없습니다'), findsNWidgets(6));
    expect(find.textContaining('가로: 시간'), findsNothing);
  });
}
