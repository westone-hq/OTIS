import 'package:vibration_checker/domain/report/chart_axes.dart';

/// 작성: 2026-12-10 09:15:53 · Codex
/// 클래스: ChartDescription
/// 목적: 앱과 PDF가 같은 그래프 설명을 한 곳에서 읽게 한다.
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
abstract final class ChartDescription {
  /// 작성: 2026-12-10 09:15:53 · Codex
  /// 함수: forAxis
  /// 목적: 해당 축의 공통 설명을 반환한다. 앱 설명이 없는 acc·jerk는 비운다.
  /// 인자: axis — 그래프 축 사양
  /// 반환: 시간축을 포함한 설명. 공통 설명이 없는 축은 null
  /// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
  static String? forAxis(ChartAxisSpec axis) => switch (axis.key) {
    'x' || 'y' => '가로: 시간 [s] · 최대 진동 · 하부층 기준 위치',
    'z' => '가로: 시간 [s] · ptp: 정속 최대 · Jptp: 가감속 최대',
    'noise' => '가로: 시간 [s] · 최대 소음 · 하부층 기준 위치',
    'vel' => '가로: 시간 [s] · 운행 속도',
    'pos' => '가로: 시간 [s] · 하부층 정지레벨 기준 위치',
    _ => null,
  };
}
