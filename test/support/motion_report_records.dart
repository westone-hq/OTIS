import 'dart:math' as math;

import 'package:vibration_checker/domain/analysis/kinematics.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';

/// 작성: 2026-12-06 19:04:54 · Codex
/// 함수: motionReportRecord
/// 목적: 정지 · 가속 · 정속 · 감속을 포함한 가상 운행을 기존 계산기로 만든다.
/// 인자: downward — 음수 속도인 하강으로 만들지
/// 반환: PDF 전후 비교와 주석 검사에 함께 쓰는 측정 결과
/// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림 검증
MeasurementResult motionReportRecord({bool downward = false}) {
  const rate = 100.0; // 가상 표본 속도 (Hz)
  final sign = downward ? -1.0 : 1.0; // 실제 곡선의 부호
  final z = List<double>.generate(2401, (i) {
    final t = i / rate; // 시작부터의 시간 (초)
    return sign *
        (t >= 3 && t < 6
            ? 40
            : t >= 18 && t < 21
            ? -40
            : 0);
  }); // 가중 전 수직 가속도 (mg)
  final motion = Kinematics.derive(z, rate); // 기존 속도 · 거리 계산
  return MeasurementResult(
    id: downward ? 'virtual_down' : 'virtual_up',
    jobNo: 'J-20261206',
    siteName: '가상 운행 검증',
    bottomFloor: -2,
    topFloor: 8,
    direction: downward ? '하강' : '상승',
    dateTime: DateTime.utc(2026, 12, 6, 1),
    sampleRate: rate,
    xSeries: List.generate(z.length, (i) => math.sin(i / 20)),
    ySeries: List.generate(z.length, (i) => 2 * math.sin(i / 30)),
    zSeries: List.generate(z.length, (i) => 3 * math.sin(i / 40)),
    noiseSeries: List.filled(z.length, 55),
    positionSeries: motion.position,
    speedSeries: motion.speed,
    accelSeries: motion.accelChart,
    jerkSeries: motion.jerk,
    maxSpeed: motion.maxSpeed,
    distance: motion.distance,
    xPtp: 2,
    yPtp: 4,
    zPtp: 6,
    noiseMax: 55,
  );
}
