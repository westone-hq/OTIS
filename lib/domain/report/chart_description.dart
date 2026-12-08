import 'package:vibration_checker/domain/report/chart_axes.dart';

/// 작성: 2026-12-08 13:18:00 · Codex
/// 클래스: ChartDescription
/// 목적: 앱과 PDF의 같은 그래프 아래에 같은 시간축·표시점 설명을 제공한다.
///       앱에 없는 acc·jerk에는 새 설명을 임의로 만들지 않는다.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
abstract final class ChartDescription {
  /// 작성: 2026-12-08 13:18:00 · Codex
  /// 함수: forAxis
  /// 목적: 축 키로 설명을 골라 두 표현 경로의 문구 중복을 없앤다.
  /// 인자: spec — 앱과 PDF가 공유하는 축 정의
  /// 반환: 그래프 아래 설명. 앱 설명이 없는 축은 null이다.
  /// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
  static String? forAxis(ChartAxisSpec spec) => switch (spec.key) {
    'x' || 'y' => '가로: 시간 [s] · 최대 진동 · 하부층 기준 위치',
    'z' => '가로: 시간 [s] · ptp: 정속 최대 · Jptp: 가감속 최대',
    'noise' => '가로: 시간 [s] · 최대 소음 · 하부층 기준 위치',
    'vel' => '가로: 시간 [s] · 운행 속도',
    'pos' => '가로: 시간 [s] · 하부층 정지레벨 기준 위치',
    _ => null,
  };
}
