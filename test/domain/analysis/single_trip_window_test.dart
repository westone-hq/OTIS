import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/analysis/half_cycle.dart';
import 'package:vibration_checker/domain/analysis/measurement_assembler.dart';
import 'package:vibration_checker/domain/analysis/motion_zones.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/motion_chart_annotation.dart';
import 'package:vibration_checker/domain/session/site_info.dart';
import '../../support/single_trip_records.dart';

/// 작성: 2026-12-10 09:24:52 · Codex
/// 함수: main
/// 목적: 새 판별기 없이 X·Y TravelWindow로 Z·Jptp·acc 범위를 통일했는지 검사한다.
///       빠른 출발·상승/하강·짧은 운행·과거 저장 구간도 확인한다.
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
void main() {
  for (final down in [false, true]) {
    for (final start in [1.5, 3.5]) {
      test('같은 TravelWindow의 Z·Jptp·acc down=$down start=$start', () {
        final result = MeasurementAssembler.assemble(
          grid: singleTripGrid(
            downward: down,
            startSec: start,
            strongX: start == 1.5,
          ),
          site: const SiteInfo(
            direction: '',
            model: '',
            jobNo: 'SINGLE',
            siteName: '시험',
            bottomFloor: '1',
            topFloor: '6',
          ),
          id: 'single',
          measuredAt: DateTime.utc(2026, 12, 10),
        ).result!;
        final window = result.travelWindow!;
        final zones = result.motionZones!;
        expect(zones.runStartIndex, window.startIndex);
        expect(zones.runEndIndex, window.endIndex);
        expect(zones.transientPaddingMs, 0);
        final pairs = ReportChartAxes.verticalPairs(result.zSeries, result)!;
        for (final pair in [pairs.steady, pairs.transient]) {
          if (pair == null) continue;
          expect(
            pair.high,
            inInclusiveRange(window.startIndex, window.endIndex),
          );
          expect(
            pair.low,
            inInclusiveRange(window.startIndex, window.endIndex),
          );
        }
        final acc = MotionChartAnnotation.from(result).accelerationIndex!;
        expect(acc, inInclusiveRange(window.startIndex, window.endIndex));
        expect(result.xPtp, isNotNull, reason: '빠른 첫 운행도 종전 XY 판별 그대로');
        if (start == 1.5) {
          expect(result.xExceeded, isTrue, reason: '첫 운행의 강진동을 버리지 않는다');
        }
      });
    }
    test('시작 흔들림은 X·Y 구간 밖에서 Z·Jptp·acc 후보로 쓰지 않는다 down=$down', () {
      final r = MeasurementAssembler.assemble(
        grid: fieldLikeSingleTripGrid(downward: down),
        site: const SiteInfo(
          direction: '',
          model: '',
          jobNo: 'FIELD_LIKE',
          siteName: '합성',
          bottomFloor: '1',
          topFloor: '8',
        ),
        id: 'field_like',
        measuredAt: DateTime.utc(2026, 12, 10),
      ).result!;
      final w = r.travelWindow!;
      expect(w.startSec, greaterThan(.8));
      final pairs = ReportChartAxes.verticalPairs(r.zSeries, r)!;
      for (final pair in [pairs.steady, pairs.transient]) {
        expect(pair, isNotNull);
        expect(pair!.high, inInclusiveRange(w.startIndex, w.endIndex));
        expect(pair.low, inInclusiveRange(w.startIndex, w.endIndex));
      }
      expect(
        MotionChartAnnotation.from(r).accelerationIndex,
        inInclusiveRange(w.startIndex, w.endIndex),
      );
    });
  }
  test('정속 없는 한 층은 기존 결측을 유지하고 acc는 같은 구간에서 표시한다', () {
    final r = MeasurementAssembler.assemble(
      grid: singleTripGrid(cruiseSec: 0, vmax: 1.5),
      site: const SiteInfo(
        direction: '',
        model: '',
        jobNo: 'SHORT',
        siteName: '시험',
        bottomFloor: '1',
        topFloor: '2',
      ),
      id: 'short',
      measuredAt: DateTime.utc(2026, 12, 10),
    ).result!;
    expect(r.xPtp, isNotNull);
    expect(r.zPtp, isNull);
    expect(r.zJptp, isNull);
    final w = r.travelWindow!;
    expect(
      MotionChartAnnotation.from(r).accelerationIndex,
      inInclusiveRange(w.startIndex, w.endIndex),
    );
  });
  test('새 구간은 0.4초 바깥의 큰 반주기를 선택하지 않는다', () {
    const zones = MotionZones(
      runStartIndex: 50,
      runEndIndex: 250,
      steadyStartIndex: 100,
      steadyEndIndex: 200,
      sampleRate: 100,
    );
    final wave = List<double>.generate(301, (i) => i.isEven ? 1 : -1);
    wave[25] = 1000;
    wave[26] = -1000;
    wave[260] = 2000;
    wave[261] = -2000;
    final p = zones.transientMaximum(wave)!;
    expect(p.value, 2);
    expect(p.firstIndex, inInclusiveRange(50, 250));
    expect(p.secondIndex, inInclusiveRange(50, 250));
    final old = MotionZones.fromMap(
      {...zones.toMap()}..remove('transientPaddingMs'),
    );
    expect(old.transientPaddingMs, 400);
    expect(
      old.transientMaximum(wave)!.value,
      4000,
      reason: '옛 기록의 저장 의미와 표시점 보존',
    );
    expect(MotionZones.fromMap(zones.toMap()).transientPaddingMs, 0);
  });
  test('구간 판별 실패는 acc 전체 최대를 대신 표시하지 않는다', () {
    final r = MeasurementResult(
      id: 'NO_WINDOW',
      jobNo: 'J',
      siteName: 'S',
      bottomFloor: 1,
      topFloor: 2,
      direction: '',
      dateTime: DateTime.utc(2026, 12, 10),
      sampleRate: 100,
      accelSeries: const [0, 9, 0],
      xSeries: const [],
      ySeries: const [],
      zSeries: const [],
      noiseSeries: const [],
      positionSeries: const [],
      speedSeries: const [],
      jerkSeries: const [],
      travelWindowFailure: '운행 거리 부족',
    );
    expect(MotionChartAnnotation.from(r).accelerationIndex, isNull);
    final old = MeasurementResult.fromMap({
      ...r.toMap(),
      'travelWindowFailure': null,
    });
    expect(
      MotionChartAnnotation.from(old).accelerationIndex,
      1,
      reason: '구간 정보 없는 과거 형식만 호환',
    );
  });
  test('새 Jptp는 두 조각을 이어 가짜 반주기를 만들지 않는다', () {
    const zones = MotionZones(
      runStartIndex: 10,
      runEndIndex: 90,
      steadyStartIndex: 30,
      steadyEndIndex: 70,
      sampleRate: 100,
    );
    final wave = List<double>.filled(101, 0);
    for (var i = 10; i < 30; i++) {
      wave[i] = 3;
    }
    for (var i = 71; i <= 90; i++) {
      wave[i] = -5;
    }
    expect(HalfCycle.maximum(wave, start: 10, end: 90), isNotNull);
    expect(zones.transientMaximum(wave), isNull);
  });
}
