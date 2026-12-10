import 'package:vibration_checker/domain/analysis/motion_zones.dart';
import 'package:vibration_checker/domain/analysis/travel_window.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';

/// 작성: 2026-12-10 10:37:23 · Codex
/// 함수: zPeakLabelRecord
/// 목적: 12/8 현장처럼 작은 Z 최대와 뒤쪽 Jptp 점이 같은 높이에 모이는
///       표시 배치를 재현한다. 실제 현장 RAW를 저장소에 복제하지 않는다.
/// 반환: 배치 전용 합성 결과. 측정 계산을 시험 값으로 바꾸지 않는다.
/// 근거: 인용 — 2026-12-10 사용자 요청: Z 빨간 점이 pos 글자를 가리지 않게 배치
MeasurementResult zPeakLabelRecord() {
  final z = List<double>.filled(5000, 0); // 50초 · 100Hz인 합성 표시 시계열
  z[50] = 300;
  z[60] = -300; // 시작 파형 때문에 실제 peak들이 틀 가운데에 가깝게 모인다
  z[3317] = 9.6;
  z[3331] = -9.5; // 정속 ptp 19.1
  z[4448] = 3.5;
  z[4459] = -3.5; // 뒤쪽 가감속 Jptp 7.0
  return MeasurementResult(
    id: 'z_label_overlap',
    jobNo: 'LAYOUT',
    siteName: '표시 배치 시험',
    bottomFloor: 1,
    topFloor: 8,
    direction: '',
    dateTime: DateTime.utc(2026, 12, 10),
    zPtp: 19.1,
    zJptp: 7,
    zPtpPositionM: 9.5,
    zA95: 2,
    distance: 21.6,
    maxSpeed: 1.01,
    sampleRate: 100,
    travelWindow: const TravelWindow(
      startIndex: 907,
      endIndex: 4531,
      startSec: 9.07,
      endSec: 45.31,
      startM: .5,
      endM: 21.1,
    ),
    motionZones: const MotionZones(
      runStartIndex: 907,
      runEndIndex: 4531,
      steadyStartIndex: 1049,
      steadyEndIndex: 4446,
      sampleRate: 100,
    ),
    xSeries: const [],
    ySeries: const [],
    zSeries: z,
    noiseSeries: const [],
    positionSeries: const [],
    speedSeries: const [],
    accelSeries: const [],
    jerkSeries: const [],
  );
}
