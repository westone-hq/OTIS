import 'dart:ui';

/// 작성: 2026-12-03 14:34:13 · Codex
/// 수정: 2026-12-03 16:00:47 · Codex
/// 클래스: ChartAnnotationLayout
/// 목적: 그래프 주석끼리 겹치지 않도록 배치하고 표시점을 피할 자리를 우선한다.
///       표시점까지 피할 자리가 없으면 주석끼리의 분리를 먼저 지키며,
///       그리는 쪽은 모든 빨간 점을 마지막에 덧그린다.
abstract final class ChartAnnotationLayout {
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: gap
  /// 목적: 연결점과 라벨, 라벨끼리 띄울 간격(dp).
  static const double gap = 8;

  /// 작성: 2026-12-03 14:34:13 · Codex
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: place
  /// 목적: 연결점 가까운 자리를 먼저 찾고, 막혔으면 위아래 빈 공간을 찾는다.
  /// 인자: bounds — 주석을 둘 수 있는 틀, size — 줄바꿈 후 라벨 크기(dp)
  ///       anchor — 표시점, occupied — 먼저 그린 라벨, markers — 모든 표시점 영역
  ///       preferBelow — Jptp를 최대 주석 아래에 두는 선호
  /// 반환: 틀 안의 라벨 자리. 라벨을 분리할 공간이 없으면 null이다.
  static Rect? place({
    required Rect bounds,
    required Size size,
    required Offset anchor,
    required List<Rect> occupied,
    required List<Rect> markers,
    bool preferBelow = false,
  }) {
    if (size.width > bounds.width || size.height > bounds.height) return null;
    final lefts = [
      anchor.dx + gap,
      anchor.dx - size.width - gap,
      bounds.left,
      bounds.right - size.width,
    ]; // 오른쪽 · 왼쪽 경계에서도 틀을 벗어나지 않는 후보
    final above = anchor.dy - size.height - gap; // 점 위 후보
    final below = anchor.dy + gap; // 점 아래 후보
    final tops = [
      if (preferBelow) below,
      above,
      if (!preferBelow) below,
      bounds.top,
      bounds.bottom - size.height,
      for (var y = bounds.top; y <= bounds.bottom - size.height; y += gap) y,
    ]; // 좁은 화면에서도 주석 두 개를 위아래 빈 곳으로 옮긴다
    for (final avoidMarkers in [true, false]) {
      for (final top in tops) {
        for (final left in lefts) {
          final box = Rect.fromLTWH(
            left.clamp(bounds.left, bounds.right - size.width).toDouble(),
            top.clamp(bounds.top, bounds.bottom - size.height).toDouble(),
            size.width,
            size.height,
          ); // 좌우 · 상하 경계 안으로 맞춘 후보
          if (occupied.any((r) => r.inflate(gap / 2).overlaps(box))) continue;
          if (avoidMarkers && markers.any((r) => r.overlaps(box))) continue;
          return box;
        }
      }
    }
    return null;
  }
}
