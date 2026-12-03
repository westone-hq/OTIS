import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/ui/features/result/chart_annotation_layout.dart';

/// 작성: 2026-12-03 14:37:09 · Codex
/// 수정: 2026-12-03 16:00:47 · Codex
/// 함수: main
/// 목적: 좁은 틀의 주석 경계와 Z 두 주석의 겹침 방지를 검사한다.
void main() {
  test('화면 좌우 · 상하 경계에서 긴 주석도 틀 안에 놓는다', () {
    const bounds = Rect.fromLTWH(40, 10, 210, 200);
    for (final anchor in [
      bounds.topLeft,
      bounds.topRight,
      bounds.bottomLeft,
      bounds.bottomRight,
      bounds.center,
    ]) {
      final markers = [
        Rect.fromCircle(center: anchor, radius: 7),
      ]; // 주석이 피해야 하는 표시점 영역
      final box = ChartAnnotationLayout.place(
        bounds: bounds,
        size: const Size(190, 55),
        anchor: anchor,
        occupied: [],
        markers: markers,
      )!; // 틀 안에서 고른 주석 영역
      expect(bounds.contains(box.topLeft), isTrue);
      expect(box.right, lessThanOrEqualTo(bounds.right));
      expect(box.bottom, lessThanOrEqualTo(bounds.bottom));
      expect(markers.any((m) => m.overlaps(box)), isFalse);
    }
  });

  test('같은 시점의 Z ptp와 Jptp도 서로와 표시점을 피한다', () {
    const bounds = Rect.fromLTWH(45, 10, 220, 220);
    const high = Offset(260, 110);
    const low = Offset(260, 135);
    final markers = [
      Rect.fromCircle(center: high, radius: 7),
      Rect.fromCircle(center: low, radius: 7),
    ]; // 주석이 피해야 하는 표시점 영역
    final first = ChartAnnotationLayout.place(
      bounds: bounds,
      size: const Size(205, 48),
      anchor: high,
      occupied: [],
      markers: markers,
    )!; // 최대 주석의 첫 배치
    final second = ChartAnnotationLayout.place(
      bounds: bounds,
      size: const Size(185, 48),
      anchor: low,
      occupied: [first],
      markers: markers,
      preferBelow: true,
    )!; // 첫 주석을 피한 Jptp 배치
    expect(first.overlaps(second), isFalse);
    expect(
      markers.any((m) => m.overlaps(first) || m.overlaps(second)),
      isFalse,
    );
  });

  test('공간이 없는 틀에서는 다른 주석 위에 겹쳐 그리지 않는다', () {
    const bounds = Rect.fromLTWH(0, 0, 100, 40);
    expect(
      ChartAnnotationLayout.place(
        bounds: bounds,
        size: const Size(100, 40),
        anchor: const Offset(0, 0),
        occupied: [bounds],
        markers: [],
      ),
      isNull,
    );
  });
}
