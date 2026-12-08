import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/report/chart_position_label.dart';
import 'package:vibration_checker/domain/report/report_metrics.dart';

/// 작성: 2026-12-06 19:04:54 · Codex
/// 수정: 2026-12-08 13:18:00 · Codex
/// 클래스: MotionChartLabel
/// 목적: 2쪽 표본과 문구를 담고, 곡선 점에 연결하지 않는 요약 라벨을 구분한다.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
class MotionChartLabel {
  /// 원본 시계열 첨자. 줄인 파형의 첨자가 아니다.
  final int index;

  /// 해당 지점에 연결할 문구. 최대속도 · 운행 거리는 표의 표기를 쓴다.
  final String text;

  /// 하강 total처럼 점 · 연결선 없이 그래프 오른쪽 위에 표시할 요약인지.
  final bool isFloating;

  /// 작성: 2026-12-06 19:04:54 · Codex
  /// 수정: 2026-12-06 19:38:45 · Codex
  /// 함수: MotionChartLabel
  /// 목적: 검증한 표본 첨자와 표시 문구를 묶는다.
  /// 인자: index — 원본 첨자, text — 표시 문구
  ///       isFloating — 실제 점 대신 그래프 오른쪽 위에 요약만 표시할지
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림
  const MotionChartLabel(this.index, this.text, {this.isFloating = false});
}

/// 작성: 2026-12-06 19:04:54 · Codex
/// 수정: 2026-12-08 13:18:00 · Codex
/// 클래스: MotionChartAnnotation
/// 목적: 저장된 시계열에서 2쪽 peak 시각 · 동시 위치 · 표 지표 주석을 고른다.
///       지표를 다시 계산하거나 결과를 수정하지 않는다. 없는 시계열의 끝값을
///       대신 읽거나, 결측 위치를 0으로 채우지 않는다.
///       교점 위치에 앱과 같은 `pos` 이름을 붙인다.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
class MotionChartAnnotation {
  /// 절댓값 최대 가속도 표본. 모두 0이거나 데이터가 없으면 null이다.
  final int? accelerationIndex;

  /// 세 그래프가 공유하는 가속도 peak 시각 (초).
  final double? peakTimeSec;

  /// 가속도 peak와 같은 첨자의 하부층 기준 위치 (m). 없으면 null이다.
  final double? positionAtPeak;

  /// 축별 곡선에 연결할 라벨. jerk에는 주석을 붙이지 않는다.
  final Map<String, List<MotionChartLabel>> labels;

  /// 작성: 2026-12-06 19:04:54 · Codex
  /// 함수: MotionChartAnnotation._
  /// 목적: 결측 확인을 마친 표시 계획을 담는다.
  /// 인자: accelerationIndex, peakTimeSec, positionAtPeak, labels — 위 필드 규칙
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림
  const MotionChartAnnotation._({
    required this.accelerationIndex,
    required this.peakTimeSec,
    required this.positionAtPeak,
    required this.labels,
  });

  /// 작성: 2026-12-06 19:04:54 · Codex
  /// 수정: 2026-12-08 13:18:00 · Codex
  /// 함수: from
  /// 목적: 새 기록의 acc는 저장한 유효 운행 peak만 표시한다. 구간 없음은 표시하지 않는다.
  ///       구버전 acc는 기존 전체 검색이다. total·최대 속도 값과 검색은 유지한다.
  ///       pos는 같은 첨자의 원래 하부층 기준 위치를 기존 형식으로 쓴다.
  /// 인자: result — 저장된 측정 결과
  /// 반환: 2쪽 표시 계획
  /// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
  static MotionChartAnnotation from(MeasurementResult result) {
    final labels = <String, List<MotionChartLabel>>{}; // 축별 표시 계획
    final rate = result.sampleRate; // 모든 시계열의 공통 표본 속도 (Hz)
    if (!rate.isFinite || rate <= 0) {
      return const MotionChartAnnotation._(
        accelerationIndex: null,
        peakTimeSec: null,
        positionAtPeak: null,
        labels: {},
      );
    }
    final saved = result.movingAnalysis?.peaks['acc']; // 원래 운행 안에서 선택한 최대
    // → 로직 이동: _absolutePeakIndex()
    final acc = result.movingAnalysis == null
        ? _absolutePeakIndex(result.accelSeries)
        : saved != null && saved.index < result.accelSeries.length
        ? saved.index
        : null; // 새 기록의 구간 없음은 전체 검색으로 대체하지 않는다
    double? position; // peak 시각의 실제 위치 (m)
    if (acc != null) {
      labels['acc'] = [MotionChartLabel(acc, 'peak')];
      if (acc < result.positionSeries.length &&
          result.positionSeries[acc].isFinite) {
        position = result.positionSeries[acc];
        labels['pos'] = [
          // → 로직 이동: ChartPositionLabel.format()
          MotionChartLabel(acc, ChartPositionLabel.format(position)),
        ];
      }
    }
    // → 로직 이동: ReportMetrics.from()
    final metrics = ReportMetrics.from(result); // 1쪽과 같은 표기 · 반올림
    final distance = metrics.travelDistance; // 저장된 전체 운행 거리
    if (distance.value != null &&
        distance.value!.isFinite &&
        distance.value! >= 0) {
      for (var i = result.positionSeries.length - 1; i >= 0; i--) {
        if (!result.positionSeries[i].isFinite) continue;
        final firstPosition = result.positionSeries.firstWhere(
          (value) => value.isFinite,
        ); // 유효한 끝점이 있어 첫 유효 위치도 반드시 있다 (m)
        (labels['pos'] ??= []).add(
          MotionChartLabel(
            i,
            '${distance.display} total',
            isFloating: result.positionSeries[i] < firstPosition,
          ),
        );
        break;
      }
    }
    // → 로직 이동: _absolutePeakIndex()
    final speed = _absolutePeakIndex(
      result.speedSeries,
      includeZero: true,
    ); // 하강은 음수, 정지 실측 0도 곡선 위에 표시한다
    if (speed != null &&
        metrics.maxSpeed.value != null &&
        metrics.maxSpeed.value!.isFinite &&
        metrics.maxSpeed.value! >= 0) {
      labels['vel'] = [
        MotionChartLabel(speed, '${metrics.maxSpeed.display} max'),
      ];
    }
    return MotionChartAnnotation._(
      accelerationIndex: acc,
      peakTimeSec: acc == null ? null : acc / rate,
      positionAtPeak: position,
      labels: Map.unmodifiable({
        for (final e in labels.entries)
          e.key: List<MotionChartLabel>.unmodifiable(e.value),
      }),
    );
  }

  /// 작성: 2026-12-06 19:04:54 · Codex
  /// 함수: _absolutePeakIndex
  /// 목적: 양 · 음수 중 절댓값이 가장 큰 유효 표본을 찾는다. 0만 있으면
  ///       가속도 peak를 만들지 않는다. 작은 실측값은 임의 문턱으로 버리지 않는다.
  /// 인자: values — 원본 시계열, includeZero — 속도 실측 0도 표시할지
  /// 반환: 첫 최대 절댓값의 첨자. 데이터 없음 · 0 제외 시 모두 0이면 null
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림
  static int? _absolutePeakIndex(
    List<double> values, {
    bool includeZero = false,
  }) {
    int? at; // 가장 큰 유효 표본의 첨자
    var peak = 0.0; // 지금까지의 절댓값 최대
    for (var i = 0; i < values.length; i++) {
      final value = values[i]; // 원래 부호를 유지한 표본
      if (value.isFinite &&
          (value.abs() > peak || (includeZero && at == null))) {
        peak = value.abs();
        at = i;
      }
    }
    return at;
  }
}
