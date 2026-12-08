import 'dart:math' as math;

import 'package:vibration_checker/domain/analysis/device_response.dart';
import 'package:vibration_checker/domain/analysis/moving_peak_analysis.dart';
import 'package:vibration_checker/domain/analysis/kinematics.dart';
import 'package:vibration_checker/domain/analysis/motion_zones.dart';
import 'package:vibration_checker/domain/analysis/ride_weighting.dart';
import 'package:vibration_checker/domain/analysis/travel_window.dart';
import 'package:vibration_checker/domain/auth/worker.dart';
import 'package:vibration_checker/domain/capture/grid_resampler.dart';
import 'package:vibration_checker/domain/config/capture_config.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/session/site_info.dart';

/// 작성: 2026-09-15 13:08:37 · 박건준
/// 클래스: MeasurementAssembleResult
/// 목적: 캡처 결과를 측정 결과 모델로 바꾼 결과를 담는다. 성공이면
///       `result`에 모델이, 실패면 `failureReason`에 사유가 들어가고
///       둘 중 하나만 채워진다.
///       실패를 빈 모델로 바꿔 돌려주지 않는다. 값이 전부 비어 있는
///       모델은 아직 재지 못한 정상 측정과 생김새가 같아서, 받는 쪽이
///       변환이 실패했다는 사실 자체를 알 수 없게 된다.
class MeasurementAssembleResult {
  /// 변환된 측정 결과. 변환하지 못했으면 null
  final MeasurementResult? result;

  /// 변환하지 못한 사유. 변환했으면 null
  final String? failureReason;

  /// 운행 거리 · 최대 속도를 적분한 움직인 구간. 저장 절차가 집계 파일
  /// (meta.txt)에 적는다. 정지 측정이거나 변환하지 못했으면 null
  final MotionWindow? motion;

  /// 작성: 2026-09-15 13:08:37 · 박건준
  /// 수정: 2026-10-20 14:05:12 · 박건준
  /// 함수: MeasurementAssembleResult.success
  /// 목적: 변환에 성공한 결과를 담는 생성자.
  /// 인자: result — 변환된 측정 결과
  ///       motion — 움직인 구간. 정지 측정이면 null
  const MeasurementAssembleResult.success(
    MeasurementResult this.result, {
    this.motion,
  }) : failureReason = null;

  /// 작성: 2026-09-15 13:08:37 · 박건준
  /// 수정: 2026-10-20 14:05:12 · 박건준
  /// 함수: MeasurementAssembleResult.failure
  /// 목적: 변환하지 못한 사유만 담는 생성자.
  /// 인자: failureReason — 변환하지 못한 사유
  const MeasurementAssembleResult.failure(String this.failureReason)
    : result = null,
      motion = null;

  /// 작성: 2026-09-15 13:08:37 · 박건준
  /// 함수: isSuccess
  /// 목적: 변환에 성공했는지 알려준다.
  /// 반환: `result`가 채워져 있고 사유가 없으면 true
  bool get isSuccess => failureReason == null && result != null;
}

/// 작성: 2026-09-15 13:08:37 · 박건준
/// 수정: 2026-12-08 11:07:57 · Codex
/// 클래스: MeasurementAssembler
/// 목적: 전처리 격자를 가중하고 모든 유효 운행의 peak·A95를 조립한다.
///       적분은 기존 Kinematics 그대로이고 구간 판별은 MovingPeakAnalysis다.
///       Z 정속·가감속 하위 영역도 공통 운행 안에서만 평가한다.
///       TravelWindow는 구버전 호환·진단용 바깥 경계이며 새 peak 범위가 아니다.
///       소음 0은 결측이다. 구간·위치 없음은 null로 보존하고 임의 값을 넣지 않는다.
/// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
class MeasurementAssembler {
  /// 작성: 2026-09-15 13:08:37 · 박건준
  /// 수정: 2026-12-08 15:54:55 · Codex
  /// 함수: assemble
  /// 목적: 기존 입력 검증·운동량·가중 계산 후 유효 운행별 최대와 A95를 낸다.
  ///       값·대표 첨자·위치·운행 번호를 함께 보존해 표와 그래프가 재검색하지 않는다.
  ///       기존 total·최대 속도·시계열·현장/작업자 정보는 유지한다.
  ///       모든 운행이 제외되면 성공 결과에 빈 분석과 null 지표를 남긴다.
  /// 인자: grid — 전처리 격자, site — 현장 정보, id — 기록 식별자, measuredAt — 벽시각
  ///       worker — 저장 시점 작업자, deviceManufacturer/deviceModel — 기종 보정 정보
  /// 반환: 측정 결과와 기존 적분 구간 또는 입력 검증 실패 사유
  /// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
  ///       인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
  static MeasurementAssembleResult assemble({
    required GridResampleResult grid,
    required SiteInfo site,
    required String id,
    required DateTime measuredAt,
    Worker? worker,
    String? deviceManufacturer,
    String? deviceModel,
  }) {
    if (grid.failureReason != null) {
      return MeasurementAssembleResult.failure(grid.failureReason!);
    }
    if (grid.samples.length < Kinematics.minimumRows) {
      return MeasurementAssembleResult.failure(
        '격자 행이 ${Kinematics.minimumRows}개보다 적어 변환할 수 없다: ${grid.samples.length}행',
      );
    }
    if (grid.gridIntervalNs <= 0) {
      return MeasurementAssembleResult.failure(
        '격자 간격이 0 이하라 샘플레이트를 구할 수 없다: ${grid.gridIntervalNs}ns',
      );
    }
    final gridRate = 1000000000 / grid.gridIntervalNs; // 격자 표본 속도 (Hz)
    // 차트용 가속도 저역(10Hz) · 기종 응답 보정 저역은 표본 속도의 절반보다
    // 낮아야 설계된다. 실제 격자(100Hz)는 늘 맞고, 어긋난 시험 격자를
    // 예외로 죽이지 않고 사유와 함께 돌려보낸다
    // → 로직 이동: DeviceResponse.filterFor()
    final compensation = DeviceResponse.filterFor(deviceModel); // 없으면 null
    final highestCutoff = math.max(
      CaptureConfig.accelChartLowpassHz,
      compensation?.lowpassHz ?? 0,
    ); // 이 함수가 설계하는 저역 가운데 가장 높은 차단 (Hz)
    if (gridRate <= 2 * highestCutoff) {
      return MeasurementAssembleResult.failure(
        '표본 속도가 저역 차단 ${highestCutoff}Hz 의 두 배 이하다: '
        '${gridRate.toStringAsFixed(1)}Hz',
      );
    }

    // → 로직 이동: SiteInfo.parseFloor()
    final bottomFloor = SiteInfo.parseFloor(site.bottomFloor); // 층 번호
    // → 로직 이동: SiteInfo.parseFloor()
    final topFloor = SiteInfo.parseFloor(site.topFloor); // 층 표기가 아니면 null
    if (bottomFloor == null || topFloor == null) {
      return MeasurementAssembleResult.failure(
        '층수를 층 번호로 바꿀 수 없다: '
        '최하층 "${site.bottomFloor}", 최상층 "${site.topFloor}"',
      );
    }

    final hasLoad = site.load.trim().isNotEmpty; // 하중을 입력했는지
    // → 로직 이동: SiteInfo.parseLoad()
    final load = SiteInfo.parseLoad(site.load); // 하중 숫자, 못 바꾸면 null
    if (hasLoad && load == null) {
      return MeasurementAssembleResult.failure(
        '하중을 0 보다 큰 숫자로 바꿀 수 없다: "${site.load}"',
      );
    }
    final notes = site.notes.trim(); // 참고사항. 비었으면 null 로 둔다

    final xSeries = <double>[]; // X축 진동 시계열 (mg)
    final ySeries = <double>[]; // Y축 진동 시계열 (mg)
    final zSeries = <double>[]; // Z축 진동 시계열 (mg)
    final noiseSeries = <double>[]; // 소음 시계열 (dBA). 0 은 미측정
    for (final sample in grid.samples) {
      xSeries.add(sample.xMg);
      ySeries.add(sample.yMg);
      zSeries.add(sample.zMg);
      noiseSeries.add(sample.noiseDba);
    }

    final sampleRate = 1000000000 / grid.gridIntervalNs; // 실측 샘플레이트 (Hz)
    final model = site.model.trim(); // 기종. 비어 있으면 아래에서 null 로 둔다
    // → 로직 이동: Kinematics.derive()
    final motion = Kinematics.derive(zSeries, sampleRate); // 파생 물리량 묶음

    // → 로직 이동: RideWeighting.canApply()
    final canWeight = // 가중을 걸 만큼 격자가 길고 촘촘한지
    RideWeighting.canApply(
      xSeries.length,
      sampleRate,
    );
    final xWeighted = canWeight
        // → 로직 이동: RideWeighting.horizontal()
        ? RideWeighting.horizontal(xSeries, sampleRate)
        : xSeries; // 지표 · 차트에 쓸 X (mg)
    final yWeighted = canWeight
        // → 로직 이동: RideWeighting.horizontal()
        ? RideWeighting.horizontal(ySeries, sampleRate)
        : ySeries; // 지표 · 차트에 쓸 Y (mg)
    // → 로직 이동: RideWeighting.vertical()
    final zRide = canWeight
        ? RideWeighting.vertical(zSeries, sampleRate)
        : zSeries; // 가중한 Z (mg). 가중을 걸 수 없으면 그대로
    final zWeighted = canWeight && compensation != null
        // → 로직 이동: DeviceResponse.apply()
        ? DeviceResponse.apply(compensation, zRide, sampleRate)
        : zRide; // 지표 · 차트에 쓸 Z (mg). 표에 있는 기종이면 보정 뒤

    // 가중하지 못한 시계열로 지표를 내지 않는다 — 기준이 원본 리포트의
    // 가중 지표 기준이라 견줄 수 없다
    final travel = canWeight
        // → 로직 이동: TravelWindow.of()
        ? TravelWindow.of(motion.travelled, sampleRate)
        : TravelWindowResult.failure(
            '가중을 걸 수 없는 격자다: ${xSeries.length}행, '
            '${sampleRate.toStringAsFixed(1)}Hz',
          ); // 운행 구간
    final window = travel.window; // 정한 구간, 못 정했으면 null
    // → 로직 이동: MovingPeakAnalysis.evaluate()
    final analysis = MovingPeakAnalysis.evaluate(
      speed: motion.speed,
      position: motion.position,
      accelSmooth: motion.accelSmooth,
      accelChart: motion.accelChart,
      axes: {'x': xWeighted, 'y': yWeighted, 'z': zWeighted},
      noise: noiseSeries,
      rate: sampleRate,
      enabled: canWeight,
      trimmedEdgeNs: grid.trimmedEdgeNs, // 앞뒤 1초 보호에 이미 버린 시간 포함
    ); // 모든 유효 운행을 독립 평가한 결과
    final xPeak = analysis.peaks['x']; // 선택한 X 최대
    final yPeak = analysis.peaks['y']; // 선택한 Y 최대
    final steadyPeak = analysis.peaks['z']; // 운행 안 정속 Z 최대
    final transientPeak = analysis.peaks['jptp']; // 운행 안 가감속 최대
    final noisePeak = analysis.peaks['noise']; // 유효 운행 안 소음 최대
    final zones = steadyPeak == null
        ? null
        : analysis.zones[steadyPeak.runNumber];

    return MeasurementAssembleResult.success(
      MeasurementResult(
        id: id,
        jobNo: site.jobNo,
        siteName: site.siteName,
        bottomFloor: bottomFloor,
        topFloor: topFloor,
        direction: site.direction,
        model: model.isEmpty ? null : model,
        load: load,
        loadUnit: load == null ? null : SiteInfo.loadUnit,
        analysisType: site.analysisType.trim().isEmpty
            ? null
            : site.analysisType,
        notes: notes.isEmpty ? null : notes,
        engineerName: worker?.name,
        employeeId: worker?.employeeId,
        company: worker?.company,
        team: worker?.team,
        dateTime: measuredAt,
        xSeries: xWeighted,
        ySeries: yWeighted,
        zSeries: zWeighted,
        noiseSeries: noiseSeries,
        noiseMax: noisePeak?.value,
        noiseMaxPositionM: noisePeak?.positionM,
        movingAnalysis: analysis,
        positionSeries: motion.position,
        speedSeries: motion.speed,
        accelSeries: motion.accelChart,
        jerkSeries: motion.jerk,
        xPtp: xPeak?.value,
        yPtp: yPeak?.value,
        xPtpPositionM: xPeak?.positionM,
        yPtpPositionM: yPeak?.positionM,
        zPtp: steadyPeak?.value,
        zJptp: transientPeak?.value,
        zPtpPositionM: steadyPeak?.positionM,
        motionZones: zones,
        motionZonesFailure: zones == null ? '유효 운행에서 정속 구간을 정하지 못했습니다' : null,
        // → 로직 이동: _steadySpeed()
        steadySpeedMps: zones == null
            ? null
            : _steadySpeed(zones, motion.speed),
        deviceManufacturer: deviceManufacturer,
        deviceModel: deviceModel,
        // → 로직 이동: DeviceResponse.compensationLabel()
        deviceCompensation: DeviceResponse.compensationLabel(deviceModel),
        // → 로직 이동: _stopMargin()
        stopMarginSec: _stopMargin(motion.speed, sampleRate),
        zJptpClippedAtEnd: zones == null ? null : false,
        xA95: analysis.a95['x'],
        yA95: analysis.a95['y'],
        zA95: analysis.a95['z'],
        maxSpeed: motion.maxSpeed,
        distance: motion.distance,
        sampleRate: sampleRate,
        travelWindow: window,
        travelWindowFailure: travel.failureReason,
      ),
      motion: motion.motion,
    );
  }

  /// 작성: 2026-10-22 19:00:00 · 박건준
  /// 함수: _stopMargin
  /// 목적: 운행 끝부터 기록 끝까지의 시간을 낸다. 운행 끝은 속도 크기가
  ///       `CaptureConfig.zoneRunSpeedMps` 를 넘은 마지막 행이다(정속 ·
  ///       가감속 구간의 운행과 같은 정의). 짧으면 결과 화면이 "정지 후
  ///       1초 이상 기다린 뒤 종료" 를 알린다(`CaptureConfig.minimumStopMarginMs`).
  /// 인자: speed — 속도 시계열 (m/s, 부호 그대로)
  ///       sampleRate — 표본 속도 (Hz)
  /// 반환: 여유 (초). 움직임이 없으면 null
  /// 식: (n − 1 − 운행 끝 첨자) / sampleRate
  static double? _stopMargin(List<double> speed, double sampleRate) {
    for (var i = speed.length - 1; i >= 0; i--) {
      if (speed[i].abs() > CaptureConfig.zoneRunSpeedMps) {
        return (speed.length - 1 - i) / sampleRate;
      }
    }
    return null;
  }

  /// 작성: 2026-10-22 15:00:00 · 박건준
  /// 수정: 2026-10-28 10:30:00 · 박건준
  /// 함수: _steadySpeed
  /// 목적: 정속 구간 평균 속도 크기를 낸다. 표시하지 않고 결과 파일에만 남겨
  ///       다른 현장에서 OTIS 최대 속도 표시 규칙을 견줄 때 쓴다.
  /// 인자: zones — 정속 · 가감속 구간
  ///       speed — 속도 시계열 (m/s, 부호 그대로)
  /// 반환: 평균 속도 크기 (m/s)
  /// 식: mean(|speed(i)|),  i = 정속 시작 .. 정속 끝
  /// 근거: 측정 — 2026-10-21 비교 7건에서 이 값을 0.05 단위로 반올림하면
  ///       OTIS 표시값(1.50 · 1.75)과 모두 같았다. 다만 OTIS 값이 두 가지뿐이고
  ///       경계 여유가 0.003 이라 근거가 약하다
  static double _steadySpeed(MotionZones zones, List<double> speed) {
    var sum = 0.0; // 정속 구간 속도 크기 합
    for (var i = zones.steadyStartIndex; i <= zones.steadyEndIndex; i++) {
      sum += speed[i].abs();
    }
    return sum / (zones.steadyEndIndex - zones.steadyStartIndex + 1);
  }
}
