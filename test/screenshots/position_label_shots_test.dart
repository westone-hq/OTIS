@Tags(['screenshot'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/ui/core/widgets/app_layout.dart';
import 'package:vibration_checker/ui/features/result/result_charts.dart';

import '../support/reference_records.dart';
import 'shot_harness.dart';

/// 작성: 2026-12-07 10:46:00 · Codex
/// 함수: main
/// 목적: 실제 그래프에서 `pos` 문구의 좁은 폭 · 큰 글씨 · 하강 · 끝 peak를 남긴다.
///       주석을 복제한 그림 대신 제품 위젯을 실제 한글 글꼴로 캡처한다.
/// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
void main() {
  setUpAll(loadShotFonts);
  for (final (name, width, factor, down, edge) in [
    ('up', 412.0, 1.0, false, false),
    ('down', 412.0, 1.0, true, false),
    ('right_edge', 360.0, 1.0, false, true),
    ('narrow_large_up', 320.0, 2.0, false, true),
    ('narrow_large_down', 320.0, 3.0, true, true),
  ]) {
    testWidgets('pos 라벨 실제 화면 $name', (tester) async {
      // → 로직 이동: setShotSize()
      setShotSize(tester, Size(width, factor > 1 ? 10000 : 2600));
      // → 로직 이동: assembleRecord()
      final base = assembleRecord(rideReferencePath).result!; // 기존 실측 조립 경로
      final count = base.xSeries.length; // 시계열 길이는 유지한다
      final result = MeasurementResult.fromMap({
        ...base
            .copyWith(
              xPtp: edge ? 648.9 : base.xPtp,
              yPtp: edge ? 648.9 : base.yPtp,
              xPtpPositionM: 0.9,
              yPtpPositionM: 0.9,
              zPtpPositionM: 0.9,
              noiseMaxPositionM: 2.1,
              speedSeries: [
                for (final v in base.speedSeries) down ? -v.abs() : v.abs(),
              ],
              positionSeries: down
                  ? base.positionSeries.reversed.toList()
                  : base.positionSeries,
              xSeries: edge
                  ? [
                      for (var i = 0; i < count; i++)
                        i == count - 1
                            ? 324.45
                            : i == count - 2
                            ? -324.45
                            : 0.0,
                    ]
                  : base.xSeries,
              ySeries: edge
                  ? [
                      for (var i = 0; i < count; i++)
                        i == count - 1
                            ? 324.45
                            : i == count - 2
                            ? -324.45
                            : 0.0,
                    ]
                  : base.ySeries,
              noiseMax: edge ? 55 : base.noiseMax,
              noiseSeries: edge
                  ? [
                      for (var i = 0; i < count; i++)
                        i == count - 1 ? 55.0 : 40.0,
                    ]
                  : base.noiseSeries,
            )
            .toMap(),
        if (edge) 'travelWindow': null,
      }); // 경계 배치를 위한 가상 입력이며 제품 계산 경로는 수정하지 않는다
      await tester.pumpWidget(
        RepaintBoundary(
          key: shotKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: shotTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(factor)),
              child: child!,
            ),
            home: Scaffold(
              body: AppScrollBody(children: [ResultCharts(result: result)]),
            ),
          ),
        ),
      );
      // → 로직 이동: settle()
      await settle(tester);
      expect(tester.takeException(), isNull);
      // → 로직 이동: capture()
      await capture(tester, 'pos_$name');
    });
  }
}
