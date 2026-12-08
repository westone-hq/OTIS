import 'dart:math' as math;

import 'package:vibration_checker/domain/analysis/measurement_assembler.dart';
import 'package:vibration_checker/domain/analysis/signal_conditioner.dart';
import 'package:vibration_checker/domain/capture/grid_resampler.dart';
import 'package:vibration_checker/domain/capture/native_event.dart';
import 'package:vibration_checker/domain/config/capture_config.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/session/site_info.dart';

/// 작성: 2026-12-08 10:40:44 · Codex
/// 수정: 2026-12-08 11:07:57 · Codex
/// 함수: fieldPatternGrid
/// 목적: 시작 흔들림 · 두 운행 · 정지 중 문 소음을 100Hz 입력으로 재현한다.
///       현장 PDF의 원시 데이터가 아니며 알려진 정답 속도로 검증한다.
/// 인자: downward — 하강, short — 0.3m 짧은 움직임, equalRamps — 같은 가감속
/// 반환: 전처리 후 조립기에 넣을 합성 격자
/// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
GridResampleResult fieldPatternGrid({
  bool downward = false,
  bool short = false,
  bool equalRamps = false,
  double rate = 100,
  double shakeStartSec = 0,
}) {
  final n = ((short ? 10 : 50) * rate).round() + 1; // 전체 행 수
  final sign = downward ? -1.0 : 1.0; // 운행 부호
  final rows = <GridSample>[]; // 조립 입력
  for (var i = 0; i < n; i++) {
    final t = i / rate; // 격자 첫 행부터 초
    // → 로직 이동: fieldPatternSpeed()
    final v = fieldPatternSpeed(t, short: short, equalRamps: equalRamps);
    // → 로직 이동: fieldPatternSpeed()
    final previous = fieldPatternSpeed(
      (i - 1) / rate,
      short: short,
      equalRamps: equalRamps,
    ); // 직전 정답 속도
    final u = t - shakeStartSec; // 전체 흔들림의 상대 시각
    final shake = u >= 0 && u < 1
        ? (500 * math.sin(2 * math.pi * 8 * u) +
                  200 * math.sin(2 * math.pi * 2 * u)) *
              math.pow(math.sin(math.pi * u), 2)
        : 0.0; // 처음 1초 휴대폰 흔들림 (mg)
    final pause = !short && t >= 16 && t <= 18 ? 12.0 : 0.0;
    final moving = v > 0.05 ? 1.0 : 0.0; // 정답 운행 진동
    rows.add(
      GridSample(
        xMg: (pause + moving) * math.sin(2 * math.pi * 5 * t),
        yMg: (pause * 1.3 + moving * 1.5) * math.sin(2 * math.pi * 6 * t),
        zMg:
            sign * (v - previous) * rate / 0.00980665 +
            shake +
            moving * 2 * math.sin(2 * math.pi * 8 * t),
        noiseDba: (!short && t >= 16 && t <= 18) || t < 1 || t > n / rate - 1
            ? 95.0
            : 55 + 2 * math.sin(2 * math.pi * 0.4 * t),
      ),
    );
  }
  return GridResampleResult(
    samples: rows,
    t0Ns: 0,
    gridIntervalNs: (1000000000 / rate).round(),
    rawUsedCount: n,
    gravityUsedCount: n,
    droppedZeroCount: 0,
    droppedBackwardCount: 0,
    droppedLinearCount: 0,
    headTrimmedRows: 0,
    tailTrimmedRows: 0,
    rawMaxSpanNs: 10000000,
    gravityMaxSpanNs: 10000000,
    degenerateSpanCount: 0,
  );
}

/// 작성: 2026-12-08 10:51:36 · Codex
/// 수정: 2026-12-08 11:07:57 · Codex
/// 함수: fieldNativeGrid
/// 목적: 현장 상황을 원시 센서 이벤트부터 중력 제거·전처리까지 재현한다.
/// 인자: downward — 하강 부호
/// 반환: 제품 수집·전처리를 거친 100Hz 격자. 현장 실측 원본은 아니다.
/// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
GridResampleResult fieldNativeGrid({
  bool downward = false,
  bool truncatedShake = false,
}) {
  final source = fieldPatternGrid(
    downward: downward,
    rate: 256,
    shakeStartSec: truncatedShake ? 0 : .6,
  ); // 앞 버림 뒤의 완전/잘린 흔들림
  final resampler = GridResampler(config: const CaptureConfig()); // 실제 환산기
  for (var i = 0; i < source.samples.length; i++) {
    final row = source.samples[i]; // 중력 성분을 더할 입력
    final time = 1000000 + (i * 1000000 / 256).round(); // 단조시각 (µs)
    resampler.onEvent(
      NativeEvent(
        type: NativeEventType.accel,
        tsUs: time,
        xMg: row.xMg,
        yMg: row.yMg,
        zMg: 1000 + row.zMg,
        dtUs: 3906,
        noiseDba: row.noiseDba,
      ),
    );
    resampler.onEvent(
      NativeEvent(
        type: NativeEventType.gravity,
        tsUs: time + 100,
        xMg: 0,
        yMg: 0,
        zMg: 1000,
        dtUs: 3906,
      ),
    );
  }
  // → 로직 이동: SignalConditioner.condition()
  return const SignalConditioner(config: CaptureConfig())
      .condition(
        // → 로직 이동: GridResampler.resample()
        resampler.resample(),
      )
      .grid;
}

/// 작성: 2026-12-08 10:40:44 · Codex
/// 함수: fieldPatternSpeed
/// 목적: 합성 입력의 정답 속도를 알려 판별 결과와 독립적으로 비교한다.
/// 인자: t — 초, short — 짧은 움직임, equalRamps — 가감속 램프 일치
/// 반환: 부호를 적용하기 전 정답 속도 (m/s)
double fieldPatternSpeed(
  double t, {
  bool short = false,
  bool equalRamps = false,
}) {
  double leg(double a, double b, double ramp, double vmax) {
    if (t <= a || t >= b) return 0;
    return vmax * math.min(1.0, math.min((t - a) / ramp, (b - t) / ramp));
  }

  if (short) return leg(3, 5, 0.5, 0.2);
  return leg(8, 13, 1.1, 1) +
      (equalRamps ? leg(26, 44.8, 1.1, 1) : leg(26, 47, 3.3, 1));
}

/// 작성: 2026-12-08 10:40:44 · Codex
/// 함수: assembleMovingGrid
/// 목적: 같은 합성 격자를 수정 전후 제품 조립기에 넣는다.
/// 인자: grid — 입력, id — 합성 기록 이름
/// 반환: 제품 분석 경로의 결과
MeasurementResult assembleMovingGrid(GridResampleResult grid, String id) =>
    MeasurementAssembler.assemble(
      grid: grid,
      site: SiteInfo(
        jobNo: id,
        siteName: '가상 검증 (실측 아님)',
        bottomFloor: '1',
        topFloor: '7',
        direction: '',
        model: '',
      ),
      id: id,
      measuredAt: DateTime.utc(2026, 12, 8),
    ).result!;

/// 작성: 2026-12-08 10:40:44 · Codex
/// 함수: simulatedUpGrid
/// 목적: 기존 SIMULATED_UP의 원래 가상 센서 생성식을 다시 수집·전처리한다.
/// 인자: downward — 하강 부호
/// 반환: 256Hz 센서 → 중력 제거 → 전처리를 거친 격자
GridResampleResult simulatedUpGrid({bool downward = false}) {
  final resampler = GridResampler(config: const CaptureConfig()); // 수집 격자기
  for (var i = 0; i < 38 * 256; i++) {
    final t = i / 256.0; // 원시 표본 시각 (초)
    final time = 1000000 + (i * 1000000 / 256).round(); // 단조시각 (µs)
    final previous = i == 0
        ? time
        : 1000000 + ((i - 1) * 1000000 / 256).round();
    var acceleration = 0.0; // 가감속 (m/s²)
    if (t >= 4 && t < 8) {
      acceleration = 0.5 * math.pow(math.sin(math.pi * (t - 4) / 4), 2);
    } else if (t >= 28 && t < 32) {
      acceleration = -0.5 * math.pow(math.sin(math.pi * (t - 28) / 4), 2);
    }
    if (downward) acceleration = -acceleration;
    final active = t >= 4 && t < 32; // 운행 영역
    final envelope = active ? 1.0 : 0.02; // 가상 진동 진폭
    resampler.onEvent(
      NativeEvent(
        type: NativeEventType.accel,
        tsUs: time,
        xMg: envelope * 1.2 * math.sin(2 * math.pi * 7 * t),
        yMg: envelope * 1.5 * math.sin(2 * math.pi * 9 * t),
        zMg:
            1000 +
            acceleration * 1000 / 9.80665 +
            envelope * 3 * math.sin(2 * math.pi * 8 * t),
        dtUs: time - previous,
        noiseDba: 46 + (active ? 8 : 0) + math.sin(2 * math.pi * 0.4 * t),
      ),
    );
    resampler.onEvent(
      NativeEvent(
        type: NativeEventType.gravity,
        tsUs: time + 100,
        xMg: 0,
        yMg: 0,
        zMg: 1000,
        dtUs: time - previous,
      ),
    );
  }
  // → 로직 이동: SignalConditioner.condition()
  return const SignalConditioner(config: CaptureConfig())
      .condition(
        // → 로직 이동: GridResampler.resample()
        resampler.resample(),
      )
      .grid;
}
