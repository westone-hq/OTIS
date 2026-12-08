import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/analysis/half_cycle.dart';
import 'package:vibration_checker/domain/analysis/kinematics.dart';
import 'package:vibration_checker/domain/analysis/moving_peak_analysis.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/measurement/result_warnings.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/chart_peak_annotation.dart';
import 'package:vibration_checker/domain/report/motion_chart_annotation.dart';
import 'package:vibration_checker/domain/report/report_metrics.dart';

import '../../support/moving_run_records.dart';
import '../../support/reference_records.dart';

/// 작성: 2026-12-08 10:40:44 · Codex
/// 수정: 2026-12-08 16:15:19 · Codex
/// 함수: main
/// 목적: 시작·문 소음·중간 정지 제외, 여러 운행의 peak·A95·위치 정합성을 검사한다.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
///       인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
void main() {
  for (final down in [false, true]) {
    test('단순 속도 정책은 잘린 충격의 잔류 속도를 보정하지 않는다 down=$down', () {
      final grid = fieldNativeGrid(downward: down, truncatedShake: true);
      final r = assembleMovingGrid(grid, 'TRUNCATED_SHAKE');
      expect(r.movingAnalysis!.runs, isNotEmpty);
      expect(r.noiseMax, 95, reason: '정지 중 소음까지 선택되는 알려진 위험을 숨기지 않는다');
      expect(
        r.movingAnalysis!.peaks['noise']!.index / r.sampleRate + .5,
        inInclusiveRange(13, 26),
      );
      final motion = Kinematics.derive(
        grid.samples.map((s) => s.zMg).toList(),
        100,
      );
      expect(r.distance, motion.distance, reason: '적분을 몰래 보정하지 않는다');
      expect(r.maxSpeed, motion.maxSpeed);
    });
  }
  for (final down in [false, true]) {
    test('원시 센서부터 시작 흔들림·두 운행·문 소음을 처리 down=$down', () {
      final grid = fieldNativeGrid(downward: down);
      final r = assembleMovingGrid(grid, 'NATIVE_FIELD');
      expect(r.movingAnalysis!.runs, hasLength(2));
      for (final peak in r.movingAnalysis!.peaks.values) {
        expect(peak.positionM, greaterThan(0));
        expect(peak.positionM, lessThanOrEqualTo(r.distance!));
        // 원시 격자의 앞 0.5초가 잘렸으므로 원시 정답 시각에 맞춘다.
        expect(
          fieldPatternSpeed(peak.index / r.sampleRate + grid.t0Ns / 1e9 - 1),
          greaterThan(0),
        );
      }
      expect(r.noiseMax, lessThanOrEqualTo(57));
      expect(r.zPtp, lessThan(100));
      final motion = Kinematics.derive(
        grid.samples.map((s) => s.zMg).toList(),
        100,
      );
      expect(r.distance, motion.distance);
      expect(r.maxSpeed, motion.maxSpeed);
    });
  }
  for (final down in [false, true]) {
    for (final equal in [false, true]) {
      test('시작 흔들림·정지·문 소음 제외, 전체 운행 평가 down=$down equal=$equal', () {
        final grid = fieldPatternGrid(downward: down, equalRamps: equal);
        final r = assembleMovingGrid(grid, 'FIELD');
        final analysis = r.movingAnalysis!;
        expect(analysis.runs, hasLength(2));
        expect(
          analysis.zones.keys,
          containsAll([1, 2]),
          reason: '완만한 뒤 운행도 평가',
        );
        for (final run in analysis.runs) {
          for (var i = run.startIndex; i <= run.endIndex; i++) {
            expect(
              fieldPatternSpeed(i / r.sampleRate, equalRamps: equal),
              greaterThan(0),
            );
          }
        }
        expect(
          analysis.peaks.keys,
          containsAll(['x', 'y', 'z', 'jptp', 'noise', 'acc']),
        );
        for (final peak in analysis.peaks.values) {
          final run = analysis.runs[peak.runNumber - 1];
          expect(run.contains(peak.index), isTrue);
          expect(run.contains(peak.firstIndex), isTrue);
          if (peak.secondIndex != null) {
            expect(run.contains(peak.secondIndex!), isTrue);
          }
          expect(peak.positionM, greaterThan(0));
          expect(peak.positionM, lessThanOrEqualTo(r.distance!));
          expect(peak.positionM, r.positionSeries[peak.index]);
          expect(peak.index / r.sampleRate, isNot(inInclusiveRange(13, 26)));
        }
        expect(r.zPtp, lessThan(100), reason: '시작 999mg 흔들림 제외');
        expect(r.zJptp, lessThan(100));
        expect(
          r.noiseMax,
          lessThanOrEqualTo(57),
          reason: '시작·중간 정지·종료 문 소음 95 제외',
        );
        expect(r.xPtp, lessThan(5));
        expect(r.yPtp, lessThan(5));
        final motion = Kinematics.derive(
          grid.samples.map((s) => s.zMg).toList(),
          100,
        );
        expect(r.distance, motion.distance);
        expect(r.maxSpeed, motion.maxSpeed);
        expect(r.positionSeries, motion.position);
        expect(r.speedSeries, motion.speed);
        expect(r.accelSeries, motion.accelChart);
        expect(r.jerkSeries, motion.jerk);
      });
    }
  }

  test('A95는 운행별 후보 전체의 백분위이며 정지·구간 사이 반주기를 포함하지 않는다', () {
    final r = assembleMovingGrid(fieldPatternGrid(), 'FIELD');
    for (final e in {'x': r.xSeries, 'y': r.ySeries, 'z': r.zSeries}.entries) {
      final values = [
        for (final run in r.movingAnalysis!.runs)
          for (final p in HalfCycle.peakToPeaks(
            e.value,
            start: run.startIndex,
            end: run.endIndex,
          ))
            p.value,
      ]..sort();
      expect(
        r.movingAnalysis!.a95[e.key],
        values[(values.length * .95).ceil() - 1],
      );
    }
  });

  test('최대 진동이 두 번째 운행에 있으면 가장 긴 구간만이 아닌 모든 구간에서 선택', () {
    final r = assembleMovingGrid(fieldPatternGrid(), 'FIELD');
    final n = r.speedSeries.length;
    final series = List.generate(
      n,
      (i) => (i > 3000 && i < 3100 ? 12.0 : 1.0) * math.sin(i * .4),
    );
    final analysis = MovingPeakAnalysis.evaluate(
      speed: r.speedSeries,
      position: r.positionSeries,
      accelSmooth: List.filled(n, 0),
      accelChart: r.accelSeries,
      axes: {'x': series, 'y': series, 'z': series},
      noise: r.noiseSeries,
      rate: r.sampleRate,
    );
    expect(analysis.peaks['x']!.runNumber, 2);
    final firstSeries = List.generate(
      n,
      (i) => (i > 1000 && i < 1100 ? 12.0 : 1.0) * math.sin(i * .4),
    );
    final first = MovingPeakAnalysis.evaluate(
      speed: r.speedSeries,
      position: r.positionSeries,
      accelSmooth: List.filled(n, 0),
      accelChart: r.accelSeries,
      axes: {'x': firstSeries, 'y': series, 'z': series},
      noise: r.noiseSeries,
      rate: r.sampleRate,
    );
    expect(first.peaks['x']!.runNumber, 1, reason: '짧은 앞 운행의 큰 peak도 보존');
  });

  test('짧은 손 움직임·시작 흔들림만 있으면 결측으로 저장하고 위치 없음 안내', () {
    final r = assembleMovingGrid(fieldPatternGrid(short: true), 'SHORT');
    expect(r.movingAnalysis!.runs, isEmpty);
    expect(r.movingAnalysis!.peaks, isEmpty);
    expect([
      r.xPtp,
      r.yPtp,
      r.zPtp,
      r.zJptp,
      r.xA95,
      r.yA95,
      r.zA95,
      r.noiseMax,
    ], everyElement(isNull));
    expect(MotionChartAnnotation.from(r).accelerationIndex, isNull);
    expect(resultWarnings(r).join(), contains('위치 정보 없음'));
  });

  test('소음·위치 결측, 역방향, 짧은 펄스에서 앱이 멈추지 않는다', () {
    expect(MovingPeakAnalysis.detectRuns([], [], 100), isEmpty);
    expect(MovingPeakAnalysis.detectRuns([1], [0], 0), isEmpty);
    final speed = List.generate(1000, (i) => i > 300 && i < 330 ? 2.0 : 0.0);
    expect(
      MovingPeakAnalysis.detectRuns(speed, List.filled(1000, 1), 100),
      isEmpty,
    );
    final reversed = [
      for (var i = 0; i < 2300; i++)
        i < 300
            ? 0.0
            : i < 1300
            ? 1.0
            : -1.0,
    ];
    final runs = MovingPeakAnalysis.detectRuns(
      reversed,
      List.filled(2300, 5),
      100,
    );
    expect(runs, hasLength(2));
    expect(runs.first.endIndex, lessThan(1300));
    expect(runs.last.startIndex, greaterThanOrEqualTo(1300));
  });

  test('새 선택은 JSON 왕복·요약에서도 보존, 구버전은 자동 재분석하지 않는다', () {
    final r = assembleMovingGrid(fieldPatternGrid(), 'FIELD');
    final map = jsonDecode(jsonEncode(r.toMap())) as Map<String, dynamic>;
    final loaded = MeasurementResult.fromMap(map);
    expect(loaded.movingAnalysis!.toMap(), r.movingAnalysis!.toMap());
    final summary = Map<String, dynamic>.from(map)
      ..removeWhere((k, _) => k.endsWith('Series'));
    expect(
      MeasurementResult.fromMap(summary).movingAnalysis!.toMap(),
      r.movingAnalysis!.toMap(),
    );
    map.remove('movingAnalysis');
    final legacy = MeasurementResult.fromMap(map);
    expect(legacy.movingAnalysis, isNull);
    expect(legacy.toMap().containsKey('movingAnalysis'), isFalse);
    expect(legacy.xPtp, r.xPtp);
    final invalid = r.movingAnalysis!.toMap()..['version'] = 99;
    expect(() => MovingPeakAnalysis.fromMap(invalid), throwsFormatException);
  });

  test('앱·PDF 표·3쪽 표시점·2쪽 acc는 분석 당시 index와 pos를 공유', () {
    final r = assembleMovingGrid(fieldPatternGrid(), 'FIELD');
    final restored = MeasurementResult.fromJson(jsonEncode(r.toMap()));
    for (final spec in [
      ReportChartAxes.x,
      ReportChartAxes.y,
      ReportChartAxes.z,
      ReportChartAxes.noise,
    ]) {
      final labels = ChartPeakAnnotation.forAxis(spec, restored);
      final peak = restored.movingAnalysis!.peaks[spec.key]!;
      final label = labels.firstWhere((a) => !a.isTransient);
      expect(label.anchorIndex, peak.index);
      expect(label.positionM, peak.positionM);
      expect(
        label.label,
        contains('pos ${peak.positionM.toStringAsFixed(1)}m'),
      );
    }
    final metrics = ReportMetrics.from(restored);
    for (final key in ['x', 'y', 'z', 'noise']) {
      final peak = restored.movingAnalysis!.peaks[key]!;
      expect(
        metrics.byKey('${key}_max')!.remarkLines!.join(),
        contains('${peak.positionM.toStringAsFixed(1)}m'),
      );
    }
    final acc = restored.movingAnalysis!.peaks['acc']!;
    final annotation = MotionChartAnnotation.from(restored);
    expect(annotation.accelerationIndex, acc.index);
    expect(annotation.positionAtPeak, acc.positionM);
  });

  test('기존 SIMULATED_UP 및 실측 기준의 total·최대속도는 main과 동일', () {
    final baseline =
        (jsonDecode(
                  File(
                    'test/fixtures/moving_peak_baseline.json',
                  ).readAsStringSync(),
                )
                as Map)['records']
            as Map;
    final cases = {
      'SIMULATED_UP': assembleMovingGrid(simulatedUpGrid(), 'SIMULATED_UP'),
      'SIMULATED_DOWN': assembleMovingGrid(
        simulatedUpGrid(downward: true),
        'SIMULATED_DOWN',
      ),
      'REFERENCE': assembleRecord(rideReferencePath).result!,
    };
    for (final e in cases.entries) {
      expect(e.value.distance, baseline[e.key]['distance']);
      expect(e.value.maxSpeed, baseline[e.key]['maxSpeed']);
      expect(e.value.movingAnalysis!.runs, isNotEmpty);
    }
  });
}
