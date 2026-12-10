import 'dart:math' as math;
import 'package:vibration_checker/domain/analysis/signal_conditioner.dart';
import 'package:vibration_checker/domain/capture/grid_resampler.dart';
import 'package:vibration_checker/domain/capture/native_event.dart';
import 'package:vibration_checker/domain/config/capture_config.dart';

/// 작성: 2026-12-10 09:24:52 · Codex
/// 함수: singleTripGrid
/// 목적: 중간 정지 없는 가상 운행을 원시 256Hz 센서부터 기존 전처리로 만든다.
/// 인자: downward — 하강, startSec — 기록 시작 후 출발 초, cruiseSec — 정속 초
///       vmax — 최대 속도, tailSec — 도착 뒤 기록 초, noNoise — 소음 미측정
///       strongX — 첫 운행 정속 부분에 큰 X 진동을 넣을지
/// 반환: 기존 앱과 같은 100Hz 전처리 격자
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
GridResampleResult singleTripGrid({
  bool downward = false,
  double startSec = 3.5,
  double cruiseSec = 8,
  double vmax = 1,
  double tailSec = 3,
  bool noNoise = false,
  bool strongX = false,
}) {
  const rate = 256.0;
  const ramp = 2.0;
  final stop = startSec + 2 * ramp + cruiseSec;
  final sign = downward ? -1.0 : 1.0;
  double speed(double t) => t <= startSec || t >= stop
      ? 0
      : sign *
            vmax *
            math.min(1.0, math.min((t - startSec) / ramp, (stop - t) / ramp));
  final rs = GridResampler(config: const CaptureConfig());
  for (var i = 0; i <= ((stop + tailSec) * rate).round(); i++) {
    final t = i / rate;
    final a = (speed(t) - speed(t - 1 / rate)) * rate;
    final moving = speed(t).abs() > .01;
    final ts = 1000000 + (i * 1000000 / rate).round();
    rs.onEvent(
      NativeEvent(
        type: NativeEventType.accel,
        tsUs: ts,
        xMg:
            (strongX && t >= startSec + 2.5 && t <= startSec + 3.1
                ? 60.0
                : moving
                ? 1.2
                : .01) *
            math.sin(2 * math.pi * 7 * t),
        yMg: (moving ? 1.5 : .01) * math.sin(2 * math.pi * 9 * t),
        zMg:
            1000 +
            a / .00980665 +
            (moving ? 3 : .01) * math.sin(2 * math.pi * 8 * t),
        dtUs: 3906,
        noiseDba: noNoise ? 0 : 53 + 2 * math.sin(2 * math.pi * .4 * t),
      ),
    );
    rs.onEvent(
      NativeEvent(
        type: NativeEventType.gravity,
        tsUs: ts + 100,
        xMg: 0,
        yMg: 0,
        zMg: 1000,
        dtUs: 3906,
      ),
    );
  }
  // → 로직 이동: GridResampler.resample(), SignalConditioner.condition()
  return const SignalConditioner(
    config: CaptureConfig(),
  ).condition(rs.resample()).grid;
}

/// 작성: 2026-12-10 09:24:52 · Codex
/// 함수: fieldLikeSingleTripGrid
/// 목적: 시작부 큰 Z 흔들림 뒤 22m 단일 운행을 만드는 100Hz 합성 입력이다.
///       원본 RAW가 없는 상황의 재현이며 실제 12/8 기록으로 주장하지 않는다.
/// 인자: downward — 하강으로 만들지
/// 반환: 이미 100Hz인 분석 입력. 시작 충격을 별도 감지·보정하지 않는다.
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
GridResampleResult fieldLikeSingleTripGrid({bool downward = false}) {
  const rate = 100.0;
  final sign = downward ? -1.0 : 1.0;
  double speed(double t) => t <= 8 || t >= 32
      ? 0
      : sign * math.min(1.0, math.min((t - 8) / 2, (32 - t) / 2));
  final samples = <GridSample>[];
  for (var i = 0; i <= 3500; i++) {
    final t = i / rate;
    final moving = speed(t).abs() > .01;
    final a = (speed(t) - speed(t - .01)) * rate;
    final shake = t >= .2 && t < .8
        ? 600 * math.sin(2 * math.pi * 10 * (t - .2))
        : 0.0;
    samples.add(
      GridSample(
        xMg: (moving ? 1.2 : .01) * math.sin(2 * math.pi * 7 * t),
        yMg: (moving ? 1.5 : .01) * math.sin(2 * math.pi * 9 * t),
        zMg:
            a / .00980665 +
            (moving ? 3 : .01) * math.sin(2 * math.pi * 8 * t) +
            shake,
        noiseDba: t < 2 || t > 33
            ? 95
            : 53 + 2 * math.sin(2 * math.pi * .4 * t),
      ),
    );
  }
  return GridResampleResult(
    samples: samples,
    t0Ns: 0,
    gridIntervalNs: 10000000,
    rawUsedCount: samples.length,
    gravityUsedCount: samples.length,
    droppedZeroCount: 0,
    droppedBackwardCount: 0,
    droppedLinearCount: 0,
    headTrimmedRows: 0,
    tailTrimmedRows: 0,
    rawMaxSpanNs: 0,
    gravityMaxSpanNs: 0,
    degenerateSpanCount: 0,
  );
}
