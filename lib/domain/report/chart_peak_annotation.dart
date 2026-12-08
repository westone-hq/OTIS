import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/chart_position_label.dart';
import 'package:vibration_checker/domain/report/report_metrics.dart';

/// 작성: 2026-12-03 14:34:12 · Codex
/// 수정: 2026-12-08 13:18:00 · Codex
/// 클래스: ChartPeakAnnotation
/// 목적: PDF와 같은 지표 · 표시점 · 저장 위치로 앱 그래프 주석을 만든다.
///       위치가 없는 옛 기록에서 시계열로 위치를 새로 추정하지 않는다.
///       위치 문구는 PDF 2쪽과 같은 `pos` 표기 함수를 사용한다.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
class ChartPeakAnnotation {
  /// 표시할 최대값. 진동은 milli-G, 소음은 dBA다.
  final double value;

  /// PDF 1쪽과 같은 하부층 정지레벨 기준 위치(m). 없거나 유효하지 않으면 null.
  final double? positionM;

  /// 표시할 원본 시계열 첨자. P2P는 봉우리 · 골, 소음은 최대 한 점이다.
  final List<int> indices;

  /// 연결선이 가리킬 첨자. P2P는 봉우리, Jptp는 골에 붙여 라벨을 나눈다.
  final int anchorIndex;

  /// 가감속 최대인지. Jptp에는 위치를 붙이지 않는다.
  final bool isTransient;

  /// 그림과 접근성 안내에 함께 쓰는 문구.
  final String label;

  /// 작성: 2026-12-03 14:34:12 · Codex
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: ChartPeakAnnotation._
  /// 목적: 유효한 최대값과 표시점이 확인된 주석만 만든다.
  /// 인자: value, positionM, indices, anchorIndex, isTransient, label
  ///       — 위 필드의 단위 · 결측 · 표시점 규칙을 따른다.
  const ChartPeakAnnotation._({
    required this.value,
    required this.positionM,
    required this.indices,
    required this.anchorIndex,
    required this.isTransient,
    required this.label,
  });

  /// 작성: 2026-12-03 14:34:12 · Codex
  /// 수정: 2026-12-08 11:07:57 · Codex
  /// 함수: forAxis
  /// 목적: 앱 최대 라벨·두 표시점·위치를 제품 공통 선택에서 읽는다.
  ///       새 기록의 연결점은 저장 위치와 같은 대표 index다. 구버전 연결점은 유지한다.
  ///       Z Jptp에는 위치 문구를 붙이지 않으며 pos 숫자 형식은 변경하지 않는다.
  /// 인자: spec — 축, result — 측정 결과
  /// 반환: 표시 가능한 최대·Jptp 주석 목록
  /// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
  static List<ChartPeakAnnotation> forAxis(
    ChartAxisSpec spec,
    MeasurementResult result,
  ) {
    // → 로직 이동: ReportChartAxes.seriesOf()
    final values = ReportChartAxes.seriesOf(spec, result); // 원본 시계열
    if (values.isEmpty) return const [];
    final annotations = <ChartPeakAnnotation>[]; // 이 축에 표시할 주석
    // → 로직 이동: ReportMetrics.from()
    // → 로직 이동: ReportChartAxes.ptpOf()
    final value = spec.key == 'noise'
        ? ReportMetrics.from(result).noiseMax.value
        : ReportChartAxes.ptpOf(spec, result); // 표와 같은 최대값
    if (value != null &&
        value.isFinite &&
        value >= 0 &&
        !(spec.scale.ignoreZeros && value == 0)) {
      // → 로직 이동: ReportChartAxes.ptpMarkers()
      final pair = ReportChartAxes.ptpMarkers(
        spec,
        values,
        result,
      ); // PDF P2P 쌍
      // → 로직 이동: ReportChartAxes.indexInTravel()
      final noiseIndex = spec.key == 'noise'
          ? ReportChartAxes.indexInTravel(values, value, result)
          : -1; // 소음은 운행 구간 안 첫 최대 지점
      final indices = pair != null
          ? <int>{pair.low, pair.high}.toList()
          : noiseIndex >= 0
          ? <int>[noiseIndex]
          : const <int>[]; // 없는 지표에 임의의 빨간 점을 찍지 않는다
      if (indices.isNotEmpty) {
        final savedPosition = switch (spec.key) {
          'x' => result.xPtpPositionM,
          'y' => result.yPtpPositionM,
          'z' => result.zPtpPositionM,
          'noise' => result.noiseMaxPositionM,
          _ => null,
        }; // PDF 표가 사용하는 저장 위치
        final position =
            savedPosition != null &&
                savedPosition.isFinite &&
                savedPosition >= 0
            ? savedPosition
            : null; // PDF와 같이 결측 · 음수 · 비유한 위치는 표시하지 않는다
        final text = spec.key == 'noise'
            ? '최대 ${value.toStringAsFixed(1)}dBA'
            : 'ptp ${value.toStringAsFixed(1)}milli-G'; // PDF와 같은 한 자리 반올림
        // → 로직 이동: ChartPositionLabel.format()
        final positionText = position == null
            ? ''
            : ', ${ChartPositionLabel.format(position)}'; // 결측이면 값만 표시
        annotations.add(
          ChartPeakAnnotation._(
            value: value,
            positionM: position,
            indices: List.unmodifiable(indices),
            anchorIndex:
                result.movingAnalysis?.peaks[spec.key]?.index ??
                pair?.high ??
                noiseIndex,
            isTransient: false,
            label: '$text$positionText',
          ),
        );
      }
    }
    if (spec.key == 'z' &&
        result.zJptp != null &&
        result.zJptp!.isFinite &&
        result.zJptp! >= 0) {
      // → 로직 이동: ReportChartAxes.verticalPairs()
      final pair = ReportChartAxes.verticalPairs(values, result)?.transient;
      // 정속 최대와 별개인 기존 PDF 가감속 최대 표시점이다.
      if (pair != null) {
        annotations.add(
          ChartPeakAnnotation._(
            value: result.zJptp!,
            positionM: null,
            indices: List.unmodifiable(<int>{pair.low, pair.high}),
            anchorIndex:
                result.movingAnalysis?.peaks['jptp']?.index ?? pair.low,
            isTransient: true,
            label: 'Jptp ${result.zJptp!.toStringAsFixed(1)}milli-G',
          ),
        );
      }
    }
    return List.unmodifiable(annotations);
  }
}
