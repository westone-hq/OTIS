/// 작성: 2026-12-07 10:46:00 · Codex
/// 수정: 2026-12-10 09:35:29 · Codex
/// 클래스: ChartPositionLabel
/// 목적: 앱 · PDF 3쪽 최대값과 PDF 2쪽 교점의 위치 이름 · 단위 · 반올림을 맞춘다.
///       표시할 표본과 결측 판단은 호출한 쪽의 기존 규칙을 따른다.
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
abstract final class ChartPositionLabel {
  /// 작성: 2026-12-07 10:46:00 · Codex
  /// 함수: format
  /// 목적: 유효한 위치에 `pos`를 붙이고 기존 소수 첫째 자리 표기를 유지한다.
  /// 인자: positionM — 호출한 쪽에서 확인한 유한한 위치 (m). 부호를 유지한다.
  /// 반환: `pos 1.7m` 꼴의 그래프 주석. total · max 문구에는 쓰지 않는다.
  /// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
  static String format(double positionM) {
    assert(positionM.isFinite); // 결측 처리는 기존 표본 선택 경로에서 끝난다
    return 'pos ${positionM.toStringAsFixed(1)}m';
  }
}
