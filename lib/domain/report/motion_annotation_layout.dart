import 'dart:math' as math;

/// 작성: 2026-12-06 19:04:54 · Codex
/// 클래스: MotionPoint
/// 목적: PDF 좌표의 연결점 하나를 표현한다(포인트, 위쪽이 큰 y).
/// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림
typedef MotionPoint = ({double x, double y});

/// 작성: 2026-12-06 19:04:54 · Codex
/// 클래스: MotionRect
/// 목적: 글자 · 점의 점유 영역을 PDF 포인트로 표현한다.
/// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림
typedef MotionRect = ({
  double left,
  double bottom,
  double width,
  double height,
});

/// 작성: 2026-12-06 19:04:54 · Codex
/// 수정: 2026-12-10 09:35:29 · Codex
/// 클래스: MotionAnnotationLayout
/// 목적: 2쪽 주석을 틀 안에 두고 다른 라벨 · 점 · 파형을 피할 빈 곳을 찾는다.
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
abstract final class MotionAnnotationLayout {
  /// 작성: 2026-12-06 19:04:54 · Codex
  /// 함수: overlaps
  /// 목적: 두 점유 영역이 실제로 겹치는지 판별한다.
  /// 인자: a, b — PDF 포인트 좌표의 네모
  /// 반환: 변만 닿으면 false, 면적이 겹치면 true
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림
  static bool overlaps(MotionRect a, MotionRect b) =>
      a.left < b.left + b.width &&
      b.left < a.left + a.width &&
      a.bottom < b.bottom + b.height &&
      b.bottom < a.bottom + a.height;

  /// 작성: 2026-12-06 19:04:54 · Codex
  /// 함수: crosses
  /// 목적: 표본 사이 선분까지 검사해 라벨 안으로 파형이 통과하는지 확인한다.
  ///       양 끝 표본만 검사하면 긴 선분이 글자를 가로지르는 것을 놓친다.
  /// 인자: box — 피할 영역, a, b — 선분 양 끝 좌표
  /// 반환: 선분이 네모에 닿거나 통과하면 true
  /// 식: 선분의 x · y 유효 매개변수 구간을 [0,1]과 차례로 교집합한다.
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림
  static bool crosses(MotionRect box, MotionPoint a, MotionPoint b) {
    var from = 0.0; // 선분에서 남은 구간의 시작 비율
    var to = 1.0; // 선분에서 남은 구간의 끝 비율
    for (final (start, delta, low, high) in [
      (a.x, b.x - a.x, box.left, box.left + box.width),
      (a.y, b.y - a.y, box.bottom, box.bottom + box.height),
    ]) {
      if (delta == 0) {
        if (start < low || start > high) return false;
        continue;
      }
      final t1 = (low - start) / delta; // 한쪽 면과 만나는 비율
      final t2 = (high - start) / delta; // 반대 면과 만나는 비율
      from = math.max(from, math.min(t1, t2));
      to = math.min(to, math.max(t1, t2));
      if (from > to) return false;
    }
    return true;
  }

  /// 작성: 2026-12-06 19:04:54 · Codex
  /// 함수: place
  /// 목적: 연결점 근처부터 틀 안 후보를 탐색해 라벨 · 점과 분리한다. 파형을
  ///       피하는 후보를 우선하고, 파형으로 빈 곳이 모두 막혔을 때만 통과하는
  ///       선분이 가장 적은 곳을 쓴다. 그리는 쪽의 흰 배경이 글자를 보호한다.
  /// 인자: bounds — 여백을 뺀 틀, width, height — 실제 라벨 크기(포인트)
  ///       anchor — 곡선 위 실제 점, occupied — 다른 라벨 · 표시점의 영역
  ///       curve — 그린 파형의 선분, guideX — 피할 세로선 가로 위치
  ///       gap — 라벨끼리와 연결점에서 띄울 거리(포인트)
  /// 반환: 고른 네모. 라벨 자체가 틀보다 크거나 분리할 자리가 없으면 null
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림
  static MotionRect? place({
    required MotionRect bounds,
    required double width,
    required double height,
    required MotionPoint anchor,
    required List<MotionRect> occupied,
    required List<MotionPoint> curve,
    double? guideX,
    required double gap,
  }) {
    if (width > bounds.width || height > bounds.height) return null;
    final right = bounds.left + bounds.width - width; // 라벨 왼쪽 좌표 상한
    final top = bounds.bottom + bounds.height - height; // 아래쪽 좌표 상한
    final lefts = <double>[
      anchor.x + gap,
      anchor.x - gap - width,
      bounds.left,
      right,
      for (var x = bounds.left; x <= right; x += math.max(width / 2, gap)) x,
    ]; // 틀의 양 끝과 연결점 양쪽을 먼저 포함한다
    final bottoms = <double>[
      anchor.y + gap,
      anchor.y - gap - height,
      anchor.y - height / 2,
      bounds.bottom,
      top,
      for (var y = bounds.bottom; y <= top; y += height / 2 + gap) y,
    ]; // 틀 높이를 골고루 탐색한다
    final candidates = <MotionRect>[
      for (final left in lefts)
        for (final bottom in bottoms)
          (
            left: left.clamp(bounds.left, right).toDouble(),
            bottom: bottom.clamp(bounds.bottom, top).toDouble(),
            width: width,
            height: height,
          ),
    ]; // 모든 후보를 틀 안에 둔다
    double proximity(MotionRect b) =>
        math.pow(b.left + width / 2 - anchor.x, 2).toDouble() +
        math.pow(b.bottom + height / 2 - anchor.y, 2).toDouble();
    candidates.sort((a, b) => proximity(a).compareTo(proximity(b)));
    MotionRect? best; // 파형이 조밀할 때 사용할 최소 교차 후보
    var fewest = double.infinity; // 선분 교차 수
    for (final box in candidates) {
      final padded = (
        left: box.left - gap / 2,
        bottom: box.bottom - gap / 2,
        width: width + gap,
        height: height + gap,
      ); // 글자 외곽의 여백
      // → 로직 이동: overlaps()
      if (occupied.any((other) => overlaps(padded, other))) continue;
      var count =
          guideX != null &&
              guideX >= padded.left &&
              guideX <= padded.left + padded.width
          ? 1
          : 0;
      for (var i = 1; i < curve.length; i++) {
        // → 로직 이동: crosses()
        if (crosses(padded, curve[i - 1], curve[i])) count++;
        if (count >= fewest) break;
      }
      if (count == 0) return box;
      if (count < fewest) {
        fewest = count.toDouble();
        best = box;
      }
    }
    return best;
  }
}
