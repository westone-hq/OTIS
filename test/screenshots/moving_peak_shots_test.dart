@Tags(['screenshot'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:vibration_checker/adapter/report/tune_report_builder.dart';
import 'package:vibration_checker/adapter/storage/measurement_repository.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/ui/features/result/result_charts.dart';
import 'package:vibration_checker/ui/features/result/result_screen.dart';

import '../support/moving_run_records.dart';
import '../support/reference_records.dart';
import 'shot_harness.dart';

/// 작성: 2026-12-08 10:40:44 · Codex
/// 수정: 2026-12-08 13:18:00 · Codex
/// 함수: main
/// 목적: 동일 입력의 수정 전후 PDF·앱 그래프·결과 목록 비교 자료를 남긴다.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('운행 구간 peak 수정 전후 캡처', (tester) async {
    final root = shotOutputDir(); // 외부에서 정한 산출물 폴더
    final original = PathProviderPlatform.instance; // 원래 저장소 제공자
    PathProviderPlatform.instance = TempPathProvider('${root.path}/store');
    addTearDown(() => PathProviderPlatform.instance = original);
    setShotSize(tester, const Size(412, 915));
    await loadShotFonts();
    final cases = <String, MeasurementResult>{
      'FIELD_PATTERN_UP': assembleMovingGrid(
        fieldPatternGrid(),
        'FIELD_PATTERN_UP',
      ),
      'FIELD_PATTERN_DOWN': assembleMovingGrid(
        fieldPatternGrid(downward: true),
        'FIELD_PATTERN_DOWN',
      ),
      'SHORT': assembleMovingGrid(fieldPatternGrid(short: true), 'SHORT'),
      'EQUAL_RAMPS': assembleMovingGrid(
        fieldPatternGrid(equalRamps: true),
        'EQUAL_RAMPS',
      ),
      'SIMULATED_UP': assembleMovingGrid(simulatedUpGrid(), 'SIMULATED_UP'),
      'SIMULATED_DOWN': assembleMovingGrid(
        simulatedUpGrid(downward: true),
        'SIMULATED_DOWN',
      ),
      'REFERENCE': assembleRecord(rideReferencePath).result!,
    }; // 재현 및 회귀 입력
    for (final entry in cases.entries) {
      await tester.runAsync(() async {
        final builder = await TuneReportBuilder.load(); // 문서마다 새 자산·렌더러
        final pdf = await builder.build(entry.value); // 이 기록의 독립 문서
        final text = latin1.decode(pdf, allowInvalid: true); // 쪽 객체 머리말
        expect(
          '/Type/Page'.allMatches(text).length -
              '/Type/Pages'.allMatches(text).length,
          3,
        );
        await File(
          '${root.path}/${entry.key}.json',
        ).writeAsString(jsonEncode(entry.value.toMap()));
        await File('${root.path}/${entry.key}.pdf').writeAsBytes(pdf);
        await MeasurementRepository.instance.save(entry.value);
      });
    }
    for (final name in [
      'FIELD_PATTERN_UP',
      'FIELD_PATTERN_DOWN',
      'SIMULATED_UP',
    ]) {
      setShotSize(tester, const Size(412, 2600)); // 여섯 카드를 한 화면에 담는 비교 캡처
      await tester.pumpWidget(
        RepaintBoundary(
          key: shotKey,
          child: MaterialApp(
            theme: shotTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: ResultCharts(result: cases[name]!),
              ),
            ),
          ),
        ),
      );
      await settle(tester);
      await capture(tester, '${name}_all_graphs');
      expect(tester.takeException(), isNull, reason: '$name 그래프와 설명');
      await tester.pumpWidget(const SizedBox());
    }
    setShotSize(tester, const Size(412, 915)); // 실제 폰 크기로 복원한다
    final result = cases['FIELD_PATTERN_UP']!; // 같은 입력의 앱 비교
    await tester.pumpWidget(
      RepaintBoundary(
        key: shotKey,
        child: MaterialApp(
          theme: shotTheme(),
          home: Scaffold(
            body: SingleChildScrollView(child: ResultCharts(result: result)),
          ),
        ),
      ),
    );
    await settle(tester);
    await capture(tester, 'graphs_top');
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -850),
    );
    await settle(tester);
    await capture(tester, 'graphs_middle');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      RepaintBoundary(
        key: shotKey,
        child: MaterialApp(
          theme: shotTheme(),
          home: ResultScreen(id: result.id),
        ),
      ),
    );
    await settle(tester);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -480));
    await settle(tester);
    await capture(tester, 'result_metrics');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
