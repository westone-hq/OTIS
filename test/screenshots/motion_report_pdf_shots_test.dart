@Tags(['screenshot'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/adapter/report/tune_report_builder.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';

import '../support/motion_report_records.dart';
import '../support/reference_records.dart';

/// 작성: 2026-12-06 19:04:54 · Codex
/// 수정: 2026-12-10 09:35:29 · Codex
/// 함수: main
/// 목적: 가상 상승 · 하강 · 오른쪽 peak의 `pos` 라벨 PDF와 입력을 남긴다.
///       결측 기록과 total · max의 기존 표기도 같은 경로로 검사한다.
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('2쪽 운동 주석 PDF 전후 비교 자료', () async {
    final root = Directory(
      Platform.environment['MOTION_PDF_DIR'] ?? 'build/motion_pdf_validation',
    ); // 검증 산출물 폴더
    await root.create(recursive: true);
    final up = motionReportRecord(); // 상승 가상 측정
    final cases = <String, MeasurementResult>{
      'up': up,
      'down': motionReportRecord(downward: true),
      for (final down in [false, true])
        '${down ? 'down' : 'up'}_end_peak': motionReportRecord(downward: down)
            .copyWith(
              accelSeries: [
                for (var i = 0; i < up.accelSeries.length; i++)
                  i == up.accelSeries.length - 1 ? -1.0 : 0.0,
              ],
            ),
      'reference': assembleRecord(rideReferencePath).result!,
      'stationary': up.copyWith(
        distance: 0,
        maxSpeed: 0,
        positionSeries: List.filled(3, 0),
        speedSeries: List.filled(3, 0),
        accelSeries: List.filled(3, 0),
        jerkSeries: List.filled(3, 0),
      ),
      'short': up.copyWith(
        positionSeries: [0],
        speedSeries: [0],
        accelSeries: [0.01],
        jerkSeries: [0],
      ),
      'missing_motion': up.copyWith(
        positionSeries: [],
        speedSeries: [],
        accelSeries: [],
        jerkSeries: [],
      ),
      'missing_position': up.copyWith(positionSeries: []),
      'missing_speed': up.copyWith(speedSeries: []),
      'near_end': up.copyWith(
        accelSeries: [0, 0.01, -0.4],
        positionSeries: [0, 1, 2],
        speedSeries: [0, -1.2, 0],
      ),
    }; // 결측 · 짧은 기록도 같은 제품 경로로 그린다
    for (final entry in cases.entries) {
      final before = jsonEncode(entry.value.toMap()); // 그리기 전 측정 데이터
      final pdf = await (await TuneReportBuilder.load()).build(entry.value);
      expect(jsonEncode(entry.value.toMap()), before);
      await File('${root.path}/${entry.key}.pdf').writeAsBytes(pdf);
      await File('${root.path}/${entry.key}.json').writeAsString(before);
    }
  });
}
