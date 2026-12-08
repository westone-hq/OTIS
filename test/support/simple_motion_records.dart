import 'dart:math' as math;
import 'package:vibration_checker/domain/analysis/signal_conditioner.dart';
import 'package:vibration_checker/domain/capture/grid_resampler.dart';
import 'package:vibration_checker/domain/capture/native_event.dart';
import 'package:vibration_checker/domain/config/capture_config.dart';

/// 작성: 2026-12-08 16:02:00 · Codex
/// 클래스: SyntheticLeg
/// 목적: 가상 운행의 물리 정답을 분석기와 독립적인 사다리꼴 속도로 정의한다.
/// 근거: 인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
class SyntheticLeg {
  final double start; // 기록 시작 기준 초
  final double ramp; // 가속·감속 각각의 초
  final double cruise; // 정속 초
  final double vmax; // 속도 크기 m/s
  /// 작성: 2026-12-08 16:02:00 · Codex
  /// 함수: SyntheticLeg
  /// 목적: 운행 시작과 가감속·정속·속도 크기를 받는다.
  /// 근거: 인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
  const SyntheticLeg(this.start, this.ramp, this.cruise, this.vmax);

  /// 작성: 2026-12-08 16:02:00 · Codex
  /// 함수: end
  /// 목적: 물리 정답의 도착 시각을 반환한다.
  /// 근거: 인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
  double get end => start + 2 * ramp + cruise;

  /// 작성: 2026-12-08 16:02:00 · Codex
  /// 함수: distance
  /// 목적: 사다리꼴 속도의 정답 이동량을 반환한다.
  /// 근거: 인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
  double get distance => vmax * (ramp + cruise);

  /// 작성: 2026-12-08 16:02:00 · Codex
  /// 함수: speed
  /// 목적: 분석기의 적분에 기대지 않고 각 시점의 정답 속도를 만든다.
  /// 근거: 인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
  double speed(double t) => t <= start || t >= end
      ? 0
      : vmax * math.min(1.0, math.min((t - start) / ramp, (end - t) / ramp));
}

/// 작성: 2026-12-08 16:02:00 · Codex
/// 클래스: SyntheticBurst
/// 목적: 알려진 시각의 진동·문 소음 자극을 정의한다.
/// 근거: 인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
class SyntheticBurst {
  final double start;
  final double end;
  final double? x;
  final double? y;
  final double? z;
  final double? noise;

  /// 작성: 2026-12-08 16:02:00 · Codex
  /// 함수: SyntheticBurst
  /// 목적: 자극 구간과 축별 진폭·소음을 받는다.
  /// 근거: 인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
  const SyntheticBurst(
    this.start,
    this.end, {
    this.x,
    this.y,
    this.z,
    this.noise,
  });
}

/// 작성: 2026-12-08 16:02:00 · Codex
/// 함수: syntheticRide
/// 목적: 원시 256Hz 센서부터 기존 환산·전처리를 거친 합성 입력과 기준선 진단을 만든다.
/// 근거: 인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
ConditionedGrid syntheticRide({
  List<SyntheticLeg> legs = const [SyntheticLeg(3.5, 2, 8, 1)],
  bool down = false,
  double tail = 3,
  double? duration,
  List<SyntheticBurst> bursts = const [],
  (double, double)? missing,
  bool noNoise = false,
  double vibrationScale = 1,
}) {
  const rate = 256.0; // 실제 네이티브 시각을 흉내 내는 표본 속도
  final end = duration ?? (legs.isEmpty ? 15 : legs.last.end + tail);
  final resampler = GridResampler(config: const CaptureConfig());
  double speed(double t) =>
      (down ? -1.0 : 1.0) * legs.fold<double>(0, (v, leg) => v + leg.speed(t));
  for (var i = 0; i <= (end * rate).round(); i++) {
    final t = i / rate; // 기록 시작 기준 물리 정답 시각
    final active = speed(t).abs() > .01;
    final acceleration = (speed(t) - speed(t - 1 / rate)) * rate;
    var x = (active ? 1.2 : .01) * vibrationScale;
    var y = (active ? 1.5 : .01) * vibrationScale;
    var z = (active ? 3.0 : .01) * vibrationScale;
    var noise = noNoise ? 0.0 : 53 + 2 * math.sin(2 * math.pi * .4 * t);
    for (final b in bursts) {
      if (t < b.start || t > b.end) continue;
      x = b.x ?? x;
      y = b.y ?? y;
      z = b.z ?? z;
      noise = noNoise ? 0 : b.noise ?? noise;
    }
    final timestamp = 1000000 + (i * 1000000 / rate).round();
    if (missing == null || t < missing.$1 || t >= missing.$2) {
      resampler.onEvent(
        NativeEvent(
          type: NativeEventType.accel,
          tsUs: timestamp,
          xMg: x * math.sin(2 * math.pi * 7 * t),
          yMg: y * math.sin(2 * math.pi * 9 * t),
          zMg:
              1000 +
              acceleration / .00980665 +
              z * math.sin(2 * math.pi * 8 * t),
          dtUs: 3906,
          noiseDba: noise,
        ),
      );
    }
    resampler.onEvent(
      NativeEvent(
        type: NativeEventType.gravity,
        tsUs: timestamp + 100,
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
  ).condition(resampler.resample());
}
