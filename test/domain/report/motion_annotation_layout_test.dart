import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/report/motion_annotation_layout.dart';

/// 작성: 2026-12-06 19:04:54 · Codex
/// 함수: main
/// 목적: 축 끝 · 라벨 · 실제 선분과의 충돌 회피를 독립된 좌표로 검증한다.
/// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림
void main() {
  const bounds = (left: 0.0, bottom: 0.0, width: 380.0, height: 52.0);
  test('긴 선분은 양 끝 표본이 상자 밖이어도 교차로 판단한다', () {
    const box = (left: 10.0, bottom: 10.0, width: 20.0, height: 10.0);
    expect(
      MotionAnnotationLayout.crosses(box, (x: 0, y: 15), (x: 100, y: 15)),
      isTrue,
    );
    expect(
      MotionAnnotationLayout.crosses(box, (x: 0, y: 0), (x: 100, y: 0)),
      isFalse,
    );
    expect(
      MotionAnnotationLayout.crosses(box, (x: 20, y: 0), (x: 20, y: 40)),
      isTrue,
    );
  });
  test('끝쪽 같은 연결점의 두 라벨도 틀 · 곡선 · 다른 라벨과 분리된다', () {
    const curve = <MotionPoint>[(x: 0, y: 30), (x: 380, y: 30)];
    final occupied = <MotionRect>[
      (left: 375, bottom: 25, width: 5, height: 10),
    ];
    for (var i = 0; i < 2; i++) {
      final box = MotionAnnotationLayout.place(
        bounds: bounds,
        width: 75,
        height: 12,
        anchor: (x: 378, y: 30),
        occupied: occupied,
        curve: curve,
        guideX: 378,
        gap: 2,
      )!;
      expect(box.left, greaterThanOrEqualTo(0));
      expect(box.left + box.width, lessThanOrEqualTo(380));
      expect(box.bottom, greaterThanOrEqualTo(0));
      expect(box.bottom + box.height, lessThanOrEqualTo(52));
      expect(MotionAnnotationLayout.crosses(box, curve[0], curve[1]), isFalse);
      expect(
        occupied.any((other) => MotionAnnotationLayout.overlaps(box, other)),
        isFalse,
      );
      occupied.add(box);
    }
  });
  test('라벨이 틀보다 크면 겹쳐 그리지 않고 배치 불가를 알린다', () {
    final box = MotionAnnotationLayout.place(
      bounds: bounds,
      width: 400,
      height: 12,
      anchor: (x: 0, y: 0),
      occupied: [],
      curve: [],
      gap: 2,
    );
    expect(box, isNull);
  });
}
