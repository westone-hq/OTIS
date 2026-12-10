import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/chart_peak_annotation.dart';
import 'package:vibration_checker/domain/report/chart_position_label.dart';
import 'package:vibration_checker/domain/report/motion_chart_annotation.dart';

import '../../support/reference_records.dart';

/// 작성: 2026-12-07 10:46:00 · Codex
/// 수정: 2026-12-10 09:35:29 · Codex
/// 함수: main
/// 목적: 공통 위치 문구의 부호 · 반올림과 앱 네 축 · PDF 2쪽의 일치를 검사한다.
///       선택 표본이나 저장된 위치를 바꾸지 않고 문구만 공유해야 한다.
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
void main() {
  test('pos 이름 외에 기존 소수 첫째 자리 · 부호 · 단위는 유지한다', () {
    for (final (value, expected) in [
      (0.0, 'pos 0.0m'),
      (0.94, 'pos 0.9m'),
      (1.75, 'pos 1.8m'),
      (-1.75, 'pos -1.8m'),
      (12345.67, 'pos 12345.7m'),
    ]) {
      // → 로직 이동: ChartPositionLabel.format()
      expect(ChartPositionLabel.format(value), expected);
    }
  });
  test('같은 위치는 앱 X · Y · Z · 소음과 PDF 교점에서 같은 문구다', () {
    final base = assembleRecord(rideReferencePath).result!; // 기존 실측 조립 경로
    for (final position in [0.0, 0.94, 1.75, 12345.67]) {
      final result = base.copyWith(
        xPtpPositionM: position,
        yPtpPositionM: position,
        zPtpPositionM: position,
        noiseMaxPositionM: position,
        positionSeries: List.filled(base.accelSeries.length, position),
      ); // 위치 선택은 유지하고 동일한 위치의 두 표현 경로만 대조한다
      final before = jsonEncode(result.toMap()); // 표시 전 원본 저장 내용
      // → 로직 이동: MotionChartAnnotation.from()
      final pdf = MotionChartAnnotation.from(result).labels['pos']!.first;
      expect(pdf.text, 'pos ${position.toStringAsFixed(1)}m');
      for (final axis in [
        ReportChartAxes.x,
        ReportChartAxes.y,
        ReportChartAxes.z,
        ReportChartAxes.noise,
      ]) {
        // → 로직 이동: ChartPeakAnnotation.forAxis()
        final app = ChartPeakAnnotation.forAxis(
          axis,
          result,
        ).first; // Jptp가 아닌 최대값 주석
        expect(app.label, endsWith(', ${pdf.text}'), reason: axis.key);
      }
      expect(
        jsonEncode(result.toMap()),
        before,
        reason: '표시 경로는 측정 데이터를 수정하지 않는다',
      );
    }
  });
}
