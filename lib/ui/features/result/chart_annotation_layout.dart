import 'dart:ui';

import 'package:vibration_checker/domain/report/motion_annotation_layout.dart';

/// 작성: 2026-12-03 14:34:13 · Codex
/// 수정: 2026-12-07 10:46:00 · Codex
/// 클래스: ChartAnnotationLayout
/// 목적: 그래프 주석끼리 겹치지 않도록 배치하고 표시점을 피할 자리를 우선한다.
///       표시점까지 피할 자리가 없으면 주석끼리의 분리를 먼저 지키며,
///       그리는 쪽은 모든 빨간 점을 마지막에 덧그린다.
///       길어진 위치 문구도 파형의 선분을 피하고, 빈 곳이 없으면 교차를 줄인다.
/// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
abstract final class ChartAnnotationLayout {
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: gap
  /// 목적: 연결점과 라벨, 라벨끼리 띄울 간격(dp).
  static const double gap = 8;

  /// 작성: 2026-12-07 11:00:00 · Codex
  /// 함수: minimumHeight
  /// 목적: 확대 · 줄바꿈한 주석이 공간 부족으로 사라지지 않게 높이를 확보한다.
  ///       첫 라벨이 중간에 놓여도 남은 주석이 위나 아래에 들어가게 한다.
  /// 인자: heights — 여백까지 잰 주석 높이들, markerDiameter — 표시점 외경 (dp)
  /// 반환: 눈금 · 틀 여백을 제외한 주석 영역의 최소 높이 (dp)
  /// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
  static double minimumHeight(List<double> heights, double markerDiameter) {
    if (heights.isEmpty) return 0;
    var sum = 0.0; // 줄바꿈한 모든 주석의 합산 높이 (dp)
    var tallest = 0.0; // 첫 주석이 틀을 나눌 때 확보할 추가 높이 (dp)
    for (final height in heights) {
      sum += height;
      if (height > tallest) tallest = height;
    }
    return sum +
        (heights.length > 1 ? tallest : 0) +
        gap * (heights.length + 1) +
        2 * markerDiameter;
  }

  /// 작성: 2026-12-03 14:34:13 · Codex
  /// 수정: 2026-12-07 10:46:00 · Codex
  /// 함수: place
  /// 목적: 연결점 가까운 자리를 먼저 찾고, 막혔으면 위아래 빈 공간을 찾는다.
  /// 인자: bounds — 주석을 둘 수 있는 틀, size — 줄바꿈 후 라벨 크기(dp)
  ///       anchor — 표시점, occupied — 먼저 그린 라벨, markers — 모든 표시점 영역
  ///       curves — 실제 그린 파형 구간들. 미측정으로 끊긴 구간은 연결하지 않는다.
  ///       preferBelow — Jptp를 최대 주석 아래에 두는 선호
  /// 반환: 틀 안의 라벨 자리. 라벨을 분리할 공간이 없으면 null이다.
  /// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
  static Rect? place({
    required Rect bounds,
    required Size size,
    required Offset anchor,
    required List<Rect> occupied,
    required List<Rect> markers,
    List<List<Offset>> curves = const [],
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
      Rect? best; // 빈 곳이 없을 때 파형 교차가 가장 적은 후보
      var fewest = double.infinity; // 지금까지 후보의 선분 교차 수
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
          var count = 0; // 이 후보가 덮는 실제 파형 선분 수
          for (final curve in curves) {
            for (var i = 1; i < curve.length; i++) {
              // → 로직 이동: MotionAnnotationLayout.crosses()
              if (MotionAnnotationLayout.crosses(
                (
                  left: box.left,
                  bottom: box.top,
                  width: box.width,
                  height: box.height,
                ),
                (x: curve[i - 1].dx, y: curve[i - 1].dy),
                (x: curve[i].dx, y: curve[i].dy),
              )) {
                count++;
              }
              if (count >= fewest) break;
            }
            if (count >= fewest) break;
          }
          if (count == 0) return box;
          if (count < fewest) {
            fewest = count.toDouble();
            best = box;
          }
        }
      }
      if (best != null) return best;
    }
    return null;
  }
}
