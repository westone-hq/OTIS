import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/chart_description.dart';

/// 작성: 2026-12-10 09:29:27 · Codex
/// 함수: main
/// 목적: 앱과 PDF가 쓰는 여섯 공통 설명과 설명 없는 acc·jerk를 고정한다.
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
void main() {
  test('축별 공통 설명은 기존 앱 문구이며 Z에 ptp·Jptp 뜻을 포함한다', () {
    expect(
      ChartDescription.forAxis(ReportChartAxes.x),
      '가로: 시간 [s] · 최대 진동 · 하부층 기준 위치',
    );
    expect(
      ChartDescription.forAxis(ReportChartAxes.y),
      ChartDescription.forAxis(ReportChartAxes.x),
    );
    expect(
      ChartDescription.forAxis(ReportChartAxes.z),
      '가로: 시간 [s] · ptp: 정속 최대 · Jptp: 가감속 최대',
    );
    expect(
      ChartDescription.forAxis(ReportChartAxes.noise),
      '가로: 시간 [s] · 최대 소음 · 하부층 기준 위치',
    );
    expect(
      ChartDescription.forAxis(ReportChartAxes.speed),
      '가로: 시간 [s] · 운행 속도',
    );
    expect(
      ChartDescription.forAxis(ReportChartAxes.position),
      '가로: 시간 [s] · 하부층 정지레벨 기준 위치',
    );
    expect(ChartDescription.forAxis(ReportChartAxes.accel), isNull);
    expect(ChartDescription.forAxis(ReportChartAxes.jerk), isNull);
  });
}
