import 'dart:math' as math;

import 'package:vibration_checker/domain/analysis/half_cycle.dart';
import 'package:vibration_checker/domain/analysis/travel_window.dart';
import 'package:vibration_checker/domain/config/capture_config.dart';

/// 작성: 2026-10-21 13:10:00 · 박건준
/// 수정: 2026-12-10 09:35:29 · Codex
/// 클래스: MotionZones
/// 목적: 한 번의 측정 구간을 정속과 가감속으로 나눈다. 새 측정의 경계는
///       X·Y와 같은 TravelWindow이며, 과거 저장 구간의 확장 규칙은 보존한다.
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
class MotionZones {
  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 수정: 2026-12-10 09:35:29 · Codex
  /// 함수: MotionZones
  /// 목적: 구간 첨자와 가감속 확장 시간을 담는다. 새 구간은 확장하지 않는다.
  /// 인자: runStartIndex, runEndIndex — 운행 첫 · 끝 첨자
  ///       steadyStartIndex, steadyEndIndex — 정속 첫 · 끝 첨자
  ///       sampleRate — 첨자를 초로 바꿀 표본 주기 (Hz)
  ///       transientPaddingMs — 가감속 확장 시간. 새 측정은 0ms
  /// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
  const MotionZones({
    required this.runStartIndex,
    required this.runEndIndex,
    required this.steadyStartIndex,
    required this.steadyEndIndex,
    required this.sampleRate,
    this.transientPaddingMs = 0,
  });

  /// 운행 첫 첨자
  final int runStartIndex;

  /// 운행 끝 첨자 (포함)
  final int runEndIndex;

  /// 정속 첫 첨자
  final int steadyStartIndex;

  /// 정속 끝 첨자 (포함)
  final int steadyEndIndex;

  /// 첨자를 초로 바꿀 표본 주기 (Hz)
  final double sampleRate;

  /// 가감속 확장 시간(ms). 새 측정은 0, 필드 없는 과거 저장 구간은 400이다.
  final int transientPaddingMs;

  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 함수: steadyStartSec
  /// 목적: 정속 시작 시각 (초, 격자 첫 행 기준).
  double get steadyStartSec => steadyStartIndex / sampleRate;

  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 함수: steadyEndSec
  /// 목적: 정속 끝 시각 (초, 격자 첫 행 기준).
  double get steadyEndSec => steadyEndIndex / sampleRate;

  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 수정: 2026-12-10 09:35:29 · Codex
  /// 함수: methodLabel
  /// 목적: 새 측정이 X·Y 공통 구간을 쓰고 가감속을 확장하지 않음을 저장한다.
  /// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
  static String get methodLabel =>
      'zones(windowXY,'
      'pk${CaptureConfig.zonePeakRatio},'
      'a<${CaptureConfig.zoneSteadyAccelMps2},'
      'min${CaptureConfig.zoneMinimumSteadyMs}ms,'
      'jpad0ms)';

  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 수정: 2026-12-10 09:35:29 · Codex
  /// 함수: steadyMaximum
  /// 목적: 정속 구간 안 최대 반주기 P2P 를 찾는다. 리포트 1쪽 "수직진동,
  ///       최대" 와 3쪽 수직 차트 `ptp` 다.
  /// 인자: series — 가중한 진동 시계열 (mg, 이 구간과 같은 격자)
  /// 반환: 최대 반주기 P2P. 반주기가 두 개도 안 되면 null
  /// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
  HalfCyclePeakToPeak? steadyMaximum(List<double> series) {
    if (steadyEndIndex >= series.length) return null;
    // → 로직 이동: HalfCycle.maximum()
    return HalfCycle.maximum(
      series,
      start: steadyStartIndex,
      end: steadyEndIndex,
    );
  }

  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 수정: 2026-12-10 09:35:29 · Codex
  /// 함수: transientMaximum
  /// 목적: 정속을 제외한 두 가감속 조각의 최대 반주기 P2P를 찾는다.
  ///       새 구간은 측정 경계를 넘지 않고, 과거 파일만 저장 당시 확장을 재현한다.
  /// 인자: series — 가중한 진동 시계열 (mg, 이 구간과 같은 격자)
  /// 반환: 최대 반주기 P2P. 두 조각 모두 반주기가 두 개도 안 되면 null
  /// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
  HalfCyclePeakToPeak? transientMaximum(List<double> series) {
    if (runEndIndex >= series.length) return null;
    final pad = _transientPadRows; // 운행 앞뒤로 넓힐 행 수
    HalfCyclePeakToPeak? best; // 두 조각 가운데 큰 것
    for (final (start, end) in <(int, int)>[
      (math.max(0, runStartIndex - pad), steadyStartIndex - 1),
      (steadyEndIndex + 1, math.min(series.length - 1, runEndIndex + pad)),
    ]) {
      if (end <= start) continue;
      // → 로직 이동: HalfCycle.maximum()
      final found = HalfCycle.maximum(series, start: start, end: end);
      if (found != null && (best == null || found.value > best.value)) {
        best = found;
      }
    }
    return best;
  }

  /// 작성: 2026-10-22 19:00:00 · 박건준
  /// 수정: 2026-12-10 09:35:29 · Codex
  /// 함수: _transientPadRows
  /// 목적: 저장된 구간의 확장 시간을 행 수로 바꾼다. 새 측정은 0이다.
  /// 식: round(transientPaddingMs / 1000 x sampleRate)
  /// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
  int get _transientPadRows => (transientPaddingMs / 1000 * sampleRate).round();

  /// 작성: 2026-10-22 19:00:00 · 박건준
  /// 수정: 2026-12-10 09:35:29 · Codex
  /// 함수: transientPadClippedAtEnd
  /// 목적: 과거 구간의 확장이 기록 끝에 막혔는지 확인한다. 새 구간은 확장하지 않는다.
  /// 인자: length — 시계열 길이 (행)
  /// 반환: 넓힌 끝이 마지막 행을 넘으면 true
  /// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
  bool transientPadClippedAtEnd(int length) =>
      runEndIndex + _transientPadRows > length - 1;

  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 수정: 2026-12-10 09:35:29 · Codex
  /// 함수: toMap
  /// 목적: 구간과 새 확장 규칙을 저장한다. 과거 기본 규칙은 기존 모양을 유지한다.
  /// 반환: 항목 이름을 열쇠로 하는 표
  /// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
  Map<String, dynamic> toMap() => <String, dynamic>{
    'runStartIndex': runStartIndex,
    'runEndIndex': runEndIndex,
    'steadyStartIndex': steadyStartIndex,
    'steadyEndIndex': steadyEndIndex,
    'sampleRate': sampleRate,
    if (transientPaddingMs != CaptureConfig.zoneTransientPaddingMs)
      'transientPaddingMs': transientPaddingMs,
    'steadyStartSec': steadyStartSec,
    'steadyEndSec': steadyEndSec,
  };

  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 수정: 2026-12-10 09:35:29 · Codex
  /// 함수: MotionZones.fromMap
  /// 목적: 저장 구간을 되읽는다. 확장 필드가 없는 과거 파일은 당시 400ms를 유지한다.
  /// 인자: map — 결과 파일에서 읽은 표
  /// 반환: 되살린 구간. 첨자나 표본 주기가 빠졌으면 `FormatException`
  /// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
  factory MotionZones.fromMap(Map<String, dynamic> map) {
    // 열쇠 하나의 첨자를 읽는다. 정수가 아니면 사유를 올린다
    int index(String key) {
      final value = map[key]; // 첨자 값
      if (value is! int) throw FormatException('구간 첨자 $key 가 없다: $value');
      return value;
    }

    final rate = map['sampleRate']; // 표본 주기 (Hz)
    if (rate is! num) throw FormatException('구간 sampleRate 가 없다: $rate');
    return MotionZones(
      runStartIndex: index('runStartIndex'),
      runEndIndex: index('runEndIndex'),
      steadyStartIndex: index('steadyStartIndex'),
      steadyEndIndex: index('steadyEndIndex'),
      sampleRate: rate.toDouble(),
      transientPaddingMs:
          (map['transientPaddingMs'] as num?)?.toInt() ??
          CaptureConfig.zoneTransientPaddingMs,
    );
  }

  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 수정: 2026-12-10 09:35:29 · Codex
  /// 함수: of
  /// 목적: 기존 정속 판별을 X·Y의 동일한 측정 구간 안에서 실행한다.
  ///       window가 없는 기존 독립 호출에만 종전 속도 경계를 사용한다.
  ///       저역 가속도 봉우리·정속 문턱·최소 길이 규칙은 변경하지 않는다.
  /// 인자: speed — 속도 시계열 (m/s, 부호 상관없음)
  ///       accelSmooth — 1.6Hz 저역 가속도 (m/s², `speed` 와 같은 길이)
  ///       sampleRate — 표본 주기 (Hz)
  ///       window — X·Y 공통 구간. 없으면 기존 독립 호출의 속도 경계
  /// 반환: 구간, 또는 정하지 못한 사유
  /// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
  static MotionZonesResult of(
    List<double> speed,
    List<double> accelSmooth,
    double sampleRate, {
    TravelWindow? window,
  }) {
    assert(speed.length == accelSmooth.length, '두 시계열 길이가 같아야 한다');
    var runStart = window?.startIndex ?? -1; // X·Y가 정한 시작 첨자
    var runEnd = window?.endIndex ?? -1; // X·Y가 정한 끝 첨자 (포함)
    if (window == null) {
      // 기존 독립 구간 도구의 호출은 종전 속도 판별을 유지한다.
      // 새 측정 조립은 항상 X·Y의 같은 TravelWindow를 전달한다.
      for (var i = 0; i < speed.length; i++) {
        if (speed[i].abs() > CaptureConfig.zoneRunSpeedMps) {
          if (runStart < 0) runStart = i;
          runEnd = i;
        }
      }
    }
    assert(runEnd < speed.length, '측정 구간은 같은 시계열 안에 있어야 한다');
    if (runStart < 0) {
      return const MotionZonesResult.failure(
        '속도가 ${CaptureConfig.zoneRunSpeedMps} m/s 를 넘는 운행이 없다',
      );
    }

    var peak = 0.0; // 운행 안 저역 가속도 크기의 최대 (m/s²)
    for (var i = runStart; i <= runEnd; i++) {
      if (accelSmooth[i].abs() > peak) peak = accelSmooth[i].abs();
    }
    final limit = peak * CaptureConfig.zonePeakRatio; // 봉우리로 보는 크기
    var accelPeak = -1; // 가속 봉우리 첨자
    var decelPeak = -1; // 감속 봉우리 첨자
    for (var i = runStart; i <= runEnd; i++) {
      if (accelSmooth[i].abs() > limit) {
        if (accelPeak < 0) accelPeak = i;
        decelPeak = i;
      }
    }

    var steadyStart = -1; // 정속 첫 첨자
    for (var i = accelPeak; i >= 0 && i <= decelPeak; i++) {
      if (accelSmooth[i].abs() < CaptureConfig.zoneSteadyAccelMps2) {
        steadyStart = i;
        break;
      }
    }
    var steadyEnd = -1; // 정속 끝 첨자
    for (var i = decelPeak; i >= accelPeak && i >= 0; i--) {
      if (accelSmooth[i].abs() < CaptureConfig.zoneSteadyAccelMps2) {
        steadyEnd = i;
        break;
      }
    }
    final minimumRows = (CaptureConfig.zoneMinimumSteadyMs / 1000 * sampleRate)
        .round(); // 정속 최소 행 수
    if (steadyStart < 0 ||
        steadyEnd < 0 ||
        steadyEnd - steadyStart + 1 < minimumRows) {
      return MotionZonesResult.failure(
        '가감속 봉우리 사이에 저역 가속도가 '
        '${CaptureConfig.zoneSteadyAccelMps2} m/s² 아래인 정속이 '
        '${CaptureConfig.zoneMinimumSteadyMs / 1000}초 이상 없다 '
        '(시작 첨자 $steadyStart, 끝 첨자 $steadyEnd)',
      );
    }
    return MotionZonesResult.success(
      MotionZones(
        runStartIndex: runStart,
        runEndIndex: runEnd,
        steadyStartIndex: steadyStart,
        steadyEndIndex: steadyEnd,
        sampleRate: sampleRate,
      ),
    );
  }
}

/// 작성: 2026-10-21 13:10:00 · 박건준
/// 클래스: MotionZonesResult
/// 목적: `MotionZones.of()` 의 결과. 구간을 정했으면 구간을, 못 정했으면
///       사유를 담는다.
class MotionZonesResult {
  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 함수: MotionZonesResult.success
  /// 목적: 정한 구간을 담는다.
  /// 인자: zones — 정한 구간
  const MotionZonesResult.success(MotionZones this.zones)
    : failureReason = null;

  /// 작성: 2026-10-21 13:10:00 · 박건준
  /// 함수: MotionZonesResult.failure
  /// 목적: 구간을 정하지 못한 사유를 담는다.
  /// 인자: failureReason — 사유
  const MotionZonesResult.failure(String this.failureReason) : zones = null;

  /// 정한 구간. 못 정했으면 null
  final MotionZones? zones;

  /// 정하지 못한 사유. 정했으면 null
  final String? failureReason;
}
