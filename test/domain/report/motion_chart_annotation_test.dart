import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/report/motion_chart_annotation.dart';
import 'package:vibration_checker/domain/report/report_metrics.dart';

import '../../support/motion_report_records.dart';

/// 작성: 2026-12-06 19:04:54 · Codex
/// 수정: 2026-12-07 10:46:00 · Codex
/// 함수: main
/// 목적: 교점의 `pos` 이름과 기존 peak 시각 · total · max 표기를 검증한다.
/// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
void main() {
  final base = motionReportRecord(); // 기존 계산기로 만든 가상 운행
  test('acc 음수 절댓값 최대 · 공통 시간 · 같은 표본의 위치를 쓴다', () {
    final result = base.copyWith(
      sampleRate: 2,
      accelSeries: [0, .8, -1, .9],
      positionSeries: [0, 1, 2.3, 8],
      speedSeries: [0, .5, -.9, 0],
    );
    final plan = MotionChartAnnotation.from(result);
    expect(plan.accelerationIndex, 2);
    expect(plan.peakTimeSec, 1);
    expect(plan.positionAtPeak, 2.3);
    expect(plan.labels['pos']!.first.text, 'pos 2.3m');
    expect(plan.labels['acc']!.single.text, 'peak');
    expect(plan.labels['vel']!.single.index, 2);
  });
  test('동률은 앞쪽 표본이며 거의 정지한 작은 값도 잃지 않는다', () {
    final plan = MotionChartAnnotation.from(
      base.copyWith(accelSeries: [0, -1e-8, 1e-8]),
    );
    expect(plan.accelerationIndex, 1);
  });
  for (final down in [false, true]) {
    test('${down ? '하강' : '상승'} 속도와 거리는 1쪽과 같은 지표 · 표기다', () {
      final result = motionReportRecord(downward: down);
      final plan = MotionChartAnnotation.from(result);
      final metrics = ReportMetrics.from(result);
      expect(
        plan.labels['vel']!.single.text,
        '${metrics.maxSpeed.display} max',
      );
      expect(
        plan.labels['pos']!.last.text,
        '${metrics.travelDistance.display} total',
      );
      final at = plan.labels['vel']!.single.index;
      expect(result.speedSeries[at].abs(), result.maxSpeed);
      expect(result.speedSeries[at].isNegative, down);
      expect(plan.labels['pos']!.last.index, result.positionSeries.length - 1);
      expect(plan.labels['pos']!.last.isFloating, down);
      if (down) expect(result.positionSeries.last, closeTo(0, 1e-9));
    });
  }
  test('운전 방향이 비어도 하강 total은 별도 요약이며 상승은 기존 점을 유지한다', () {
    final down = motionReportRecord(downward: true).copyWith(direction: '');
    expect(
      MotionChartAnnotation.from(down).labels['pos']!.last.isFloating,
      isTrue,
    );
    final up = motionReportRecord().copyWith(direction: '하강');
    expect(
      MotionChartAnnotation.from(up).labels['pos']!.last.isFloating,
      isFalse,
      reason: '저장 문자열 대신 실제 위치 곡선에 맞춰 표시만 구분한다',
    );
    expect(up.direction, '하강', reason: '기록 자체의 방향은 바꾸지 않는다');
  });
  test('라벨 값을 곡선 끝값이나 속도 시계열에서 다시 계산하지 않는다', () {
    final result = base.copyWith(
      distance: 123.456,
      maxSpeed: 1.239,
      positionSeries: [0, 3],
      speedSeries: [0, -.7],
    );
    final plan = MotionChartAnnotation.from(result);
    expect(plan.labels['pos']!.last.text, '123m total');
    expect(plan.labels['vel']!.single.text, '1.24m/s max');
    expect(plan.labels['vel']!.single.index, 1);
  });
  test('과거 기록의 짧은 위치는 peak 끝으로 잘라 대신 읽지 않는다', () {
    final plan = MotionChartAnnotation.from(base.copyWith(positionSeries: [0]));
    expect(plan.positionAtPeak, isNull);
    expect(plan.labels['pos'], hasLength(1));
    expect(plan.labels['pos']!.single.text, endsWith(' total'));
  });
  test('빈 기록 · 하나의 표본 · 정지 기록도 가짜 peak를 만들지 않는다', () {
    for (final accel in <List<double>>[
      [],
      [0],
      [0, 0, 0],
    ]) {
      final plan = MotionChartAnnotation.from(
        base.copyWith(accelSeries: accel, positionSeries: [], speedSeries: []),
      );
      expect(plan.accelerationIndex, isNull);
      expect(plan.peakTimeSec, isNull);
      expect(plan.labels, isEmpty);
    }
    final one = MotionChartAnnotation.from(
      base.copyWith(accelSeries: [.01], positionSeries: [0], speedSeries: [0]),
    );
    expect(one.accelerationIndex, 0);
    expect(one.positionAtPeak, 0);
  });
  test('위치 · 속도 · 표 지표가 없는 기록에는 없는 라벨을 붙이지 않는다', () {
    final result = MeasurementResult.fromMap({
      ...base.toMap(),
      'positionSeries': null,
      'speedSeries': null,
      'maxSpeed': null,
      'distance': null,
    });
    final plan = MotionChartAnnotation.from(result);
    expect(plan.labels.keys, ['acc']);
    expect(plan.positionAtPeak, isNull);
  });
  test('표본 속도가 유효하지 않으면 시간 라벨을 만들지 않는다', () {
    for (final rate in [0.0, -1.0, double.nan, double.infinity]) {
      expect(
        MotionChartAnnotation.from(base.copyWith(sampleRate: rate)).labels,
        isEmpty,
      );
    }
  });
  test('정지 실측 0은 미측정으로 버리지 않고 속도 · 거리 표기만 유지한다', () {
    final result = base.copyWith(
      accelSeries: [0, 0],
      speedSeries: [0, 0],
      positionSeries: [0, 0],
      distance: 0,
      maxSpeed: 0,
    );
    final plan = MotionChartAnnotation.from(result);
    expect(plan.labels['vel']!.single.text, '0.00m/s max');
    expect(plan.labels['pos']!.single.text, '0.0m total');
    expect(plan.peakTimeSec, isNull);
  });
}
