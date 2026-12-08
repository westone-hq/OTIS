import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/chart_peak_annotation.dart';
import 'package:vibration_checker/domain/report/report_metrics.dart';

import '../../support/reference_records.dart';

/// 작성: 2026-12-03 14:37:08 · Codex
/// 수정: 2026-12-03 16:00:47 · Codex
/// 함수: _without
/// 목적: `copyWith()`로 지울 수 없는 옛 결측 필드를 실제 저장 형식으로 만든다.
/// 인자: result — 기준 결과, keys — null로 비울 저장 필드
/// 반환: 지정 필드가 결측인 호환 시험 결과
MeasurementResult _without(MeasurementResult result, Iterable<String> keys) {
  final map = result.toMap(); // 변경할 시험용 저장 데이터
  for (final key in keys) {
    map[key] = null;
  }
  return MeasurementResult.fromMap(map);
}

/// 작성: 2026-12-03 14:37:08 · Codex
/// 수정: 2026-12-08 11:07:57 · Codex
/// 함수: main
/// 목적: 표와 앱의 Peak 값 · 위치 일치, 결측 호환, Jptp 구분을 검사한다.
///       앱 위치의 `pos` 이름과 1쪽 거리 문장의 기존 표기를 구분한다.
/// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
void main() {
  final reference = assembleRecord(
    rideReferencePath,
  ).result!; // 기존 실측 회귀 기록에서 조립한 기준 결과
  final axes = [
    ReportChartAxes.x,
    ReportChartAxes.y,
    ReportChartAxes.z,
    ReportChartAxes.noise,
  ]; // PDF와 주석을 대조할 네 축

  test('네 축 최대값 · 거리 · 반올림은 PDF 1쪽 표와 동일하다', () {
    final result = reference.copyWith(
      xPtpPositionM: 7.25,
      yPtpPositionM: 13.56,
      zPtpPositionM: 2.34,
      noiseMaxPositionM: 6.78,
    ); // 이번 경계 조건을 적용한 시험 결과
    final metrics = ReportMetrics.from(result); // 같은 결과로 만든 PDF 지표
    final rows = [
      metrics.xMax,
      metrics.yMax,
      metrics.zMax,
      metrics.noiseMax,
    ]; // 축 순서에 맞춘 PDF 최대 지표
    for (var i = 0; i < axes.length; i++) {
      final annotation = ChartPeakAnnotation.forAxis(
        axes[i],
        result,
      ).singleWhere((a) => !a.isTransient); // 현재 축의 최대값 · 위치 주석
      expect(annotation.value, rows[i].value);
      expect(annotation.label, contains(rows[i].value!.toStringAsFixed(1)));
      expect(
        rows[i].remarkLines!.join(' '),
        contains('${annotation.positionM!.toStringAsFixed(1)}m에서'),
      );
      expect(
        annotation.label,
        endsWith(', pos ${annotation.positionM!.toStringAsFixed(1)}m'),
      );
      final values = ReportChartAxes.seriesOf(axes[i], result); // 현재 축의 원본 시계열
      expect(
        annotation.indices.every((at) => at >= 0 && at < values.length),
        isTrue,
      );
    }
  });

  test('진동 빨간 점은 PDF와 같은 P2P 봉우리와 골이다', () {
    for (final axis in axes.take(3)) {
      final values = ReportChartAxes.seriesOf(axis, reference); // 현재 축의 원본 시계열
      final pair = ReportChartAxes.ptpMarkers(
        axis,
        values,
        reference,
      )!; // PDF 규칙으로 고른 봉우리 · 골
      final annotation = ChartPeakAnnotation.forAxis(
        axis,
        reference,
      ).first; // 현재 축의 최대값 · 위치 주석
      expect(annotation.indices.toSet(), {pair.low, pair.high});
    }
  });

  test('Z의 Jptp는 PDF 가감속 최대 쌍과 같은 값이며 거리가 붙지 않는다', () {
    final annotations = ChartPeakAnnotation.forAxis(
      ReportChartAxes.z,
      reference,
    ); // 정속 · 가감속을 구분할 Z 주석
    final transient = annotations.singleWhere(
      (a) => a.isTransient,
    ); // 가감속 최대만 고른 주석
    final pair = ReportChartAxes.verticalPairs(
      reference.zSeries,
      reference,
    )!.transient!; // PDF 규칙으로 고른 봉우리 · 골
    expect(transient.value, reference.zJptp);
    expect(transient.indices.toSet(), {pair.high, pair.low});
    expect(transient.positionM, isNull);
    expect(
      transient.label,
      'Jptp ${reference.zJptp!.toStringAsFixed(1)}milli-G',
    );
    expect(
      ChartPeakAnnotation.forAxis(
        ReportChartAxes.z,
        _without(reference, ['zJptp']),
      ).where((a) => a.isTransient),
      isEmpty,
    );
  });

  test('위치 없는 옛 기록은 재계산하거나 0을 채우지 않고 최대값만 표시한다', () {
    final legacy = _without(reference, [
      'xPtpPositionM',
      'yPtpPositionM',
      'zPtpPositionM',
      'noiseMaxPositionM',
    ]); // 선택 위치 필드가 없는 이전 기록
    for (final axis in axes) {
      final annotation = ChartPeakAnnotation.forAxis(
        axis,
        legacy,
      ).first; // 현재 축의 최대값 · 위치 주석
      expect(annotation.positionM, isNull);
      expect(annotation.label, isNot(contains(',')));
    }
  });

  test('0m는 측정 위치이며 음수 · NaN · 무한대 위치는 표시하지 않는다', () {
    for (final position in [0.0, -1.0, double.nan, double.infinity]) {
      final annotation = ChartPeakAnnotation.forAxis(
        ReportChartAxes.x,
        reference.copyWith(xPtpPositionM: position),
      ).single; // 현재 축의 최대값 · 위치 주석
      expect(annotation.positionM, position == 0 ? 0 : null);
      expect(annotation.label.endsWith(', pos 0.0m'), position == 0);
    }
  });

  test('구버전 소음은 기존 단일 구간 안 첫 최대를 다시 찾는다', () {
    final window = reference.travelWindow!; // 소음 지표를 낸 운행 구간
    final values = List<double>.filled(
      reference.noiseSeries.length,
      40,
    ); // 현재 축의 원본 시계열
    values[0] = 99;
    values[window.startIndex + 5] = 70;
    values[window.startIndex + 10] = 70;
    final result = _without(reference, ['movingAnalysis']).copyWith(
      noiseSeries: values,
      noiseMax: 70,
      noiseMaxPositionM: 0,
    ); // 이번 경계 조건을 적용한 시험 결과
    final annotation = ChartPeakAnnotation.forAxis(
      ReportChartAxes.noise,
      result,
    ).single; // 현재 축의 최대값 · 위치 주석
    expect(annotation.indices, [window.startIndex + 5]);
    expect(annotation.label, '최대 70.0dBA, pos 0.0m');
  });

  test('미측정 소음과 값 없는 진동에는 임의 Peak 점이나 값을 만들지 않는다', () {
    final result = _without(reference, [
      'xPtp',
      'yPtp',
      'zPtp',
      'zJptp',
      'noiseMax',
    ]).copyWith(noiseSeries: const []); // 이번 경계 조건을 적용한 시험 결과
    for (final axis in axes) {
      expect(ChartPeakAnnotation.forAxis(axis, result), isEmpty);
    }
    expect(
      ChartPeakAnnotation.forAxis(
        ReportChartAxes.noise,
        reference.copyWith(
          noiseSeries: List.filled(reference.noiseSeries.length, 0),
          noiseMax: 0,
        ),
      ),
      isEmpty,
    );
  });

  test('속도 · 위치에는 진동/소음 주석을 붙이지 않고 하강 부호도 보존한다', () {
    final down = reference.copyWith(
      speedSeries: const [0, -0.8, -1.2, 0],
      positionSeries: const [24, 18, 4, 0],
    ); // 속도가 음수인 하강 시험 결과
    for (final axis in [ReportChartAxes.speed, ReportChartAxes.position]) {
      expect(ChartPeakAnnotation.forAxis(axis, down), isEmpty);
    }
    expect(
      ReportChartAxes.seriesOf(ReportChartAxes.speed, down),
      down.speedSeries,
    );
    expect(
      ReportChartAxes.speed.rangeFor(down.speedSeries).min,
      lessThan(-1.2),
    );
  });
}
