import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/report/motion_annotation_layout.dart';
import 'package:vibration_checker/domain/report/report_layout.dart';
import 'package:vibration_checker/ui/features/result/chart_annotation_layout.dart';

/// 작성: 2026-12-03 14:37:09 · Codex
/// 수정: 2026-12-07 13:55:45 · Codex
/// 함수: main
/// 목적: 좁은 틀 · 큰 글자의 긴 위치 주석과 Z 두 주석의 분리를 검사한다.
///       오른쪽 peak에서도 파형 선분을 피하는지 확인한다.
///       실제 본문 글꼴만 앱 자산에서 읽어 SDK 아이콘 캐시에 의존하지 않는다.
/// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
///       측정 — 2026-12-07 Ubuntu Actions의 Material 아이콘 폰트 캐시 부재로
///       `loadShotFonts()`를 부른 준비 단계가 실패했다(실행 47752095808).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final loader = FontLoader('Roboto')
      ..addFont(rootBundle.load(ReportLayout.regularFontAsset))
      ..addFont(rootBundle.load(ReportLayout.boldFontAsset));
    // 실제 한글 글꼴의 줄바꿈 크기는 유지하며 사용하지 않는 아이콘은 읽지 않는다
    // → 로직 이동: FontLoader.load()
    await loader.load();
  });
  test('3배 글자 · 좁은 실제 그림 폭에서도 높이를 늘려 두 라벨을 모두 놓는다', () {
    final heights = <double>[]; // 폭 100dp로 줄바꿈한 실제 라벨 상자 높이
    for (final text in ['ptp 648.9milli-G, pos 0.9m', 'Jptp 648.9milli-G']) {
      final label = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: const TextScaler.linear(3),
      )..layout(maxWidth: 92); // 틀 폭에서 상자 안 여백 8dp를 뺀다
      heights.add(label.height + 8);
      label.dispose();
    }
    final height = ChartAnnotationLayout.minimumHeight(heights, 14);
    // 눈금 폭 때문에 세로로 길게 줄바꿈해도 모든 주석을 보장할 높이
    expect(height, greaterThan(660));
    for (final anchorY in [0.0, height / 2, height]) {
      final bounds = Rect.fromLTWH(0, 0, 100, height); // 실제 라벨 허용 영역
      final occupied = <Rect>[]; // 먼저 놓은 주석
      for (final h in heights) {
        final box = ChartAnnotationLayout.place(
          bounds: bounds,
          size: Size(100, h),
          anchor: Offset(100, anchorY),
          occupied: occupied,
          markers: [],
        ); // 틀을 가득 쓰는 최악의 줄바꿈 폭에서도 두 주석을 분리한다
        expect(box, isNotNull);
        expect(occupied.any((r) => r.overlaps(box!)), isFalse);
        occupied.add(box!);
      }
    }
  });
  for (final width in [320.0, 360.0, 412.0]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      test('폭 $width · 글자 $scale 배에서 pos와 Jptp는 틀 안에 분리된다', () {
        final bounds = Rect.fromLTWH(70, 16, width - 126, 200 * scale);
        // 카드 여백 · 세로 눈금을 제외한 좁은 실제 그래프 영역 (dp)
        final anchors = [
          bounds.centerRight,
          bounds.centerRight + const Offset(0, 8),
        ];
        // 상승 · 하강과 무관하게 오른쪽 끝 연결점을 사용한다
        final curves = [
          [bounds.centerLeft, bounds.centerRight],
        ]; // 양 끝 사이 선분도 피해야 하는 수평 파형
        final occupied = <Rect>[]; // 먼저 놓은 주석
        for (final (i, text) in [
          'ptp 648.9milli-G, pos 12345.7m',
          'Jptp 648.9milli-G',
        ].indexed) {
          final painter = TextPainter(
            text: TextSpan(
              text: text,
              style: const TextStyle(
                fontSize: 16,
                fontFamily: 'Roboto',
                fontWeight: FontWeight.w700,
              ),
            ),
            textDirection: TextDirection.ltr,
            textScaler: TextScaler.linear(scale),
          )..layout(maxWidth: bounds.width - 8); // 제품과 같은 줄바꿈 · 글자 확대
          final box = ChartAnnotationLayout.place(
            bounds: bounds,
            size: Size(painter.width + 8, painter.height + 8),
            anchor: anchors[i],
            occupied: occupied,
            markers: [
              for (final a in anchors) Rect.fromCircle(center: a, radius: 7),
            ],
            curves: curves,
            preferBelow: i == 1,
          ); // 확대된 실제 글자 폭 · 높이를 배치에 전달한다
          painter.dispose();
          expect(box, isNotNull);
          expect(box!.left, greaterThanOrEqualTo(bounds.left));
          expect(box.right, lessThanOrEqualTo(bounds.right));
          expect(box.top, greaterThanOrEqualTo(bounds.top));
          expect(box.bottom, lessThanOrEqualTo(bounds.bottom));
          expect(occupied.any((r) => r.overlaps(box)), isFalse);
          occupied.add(box);
        }
      });
    }
  }
  test('표시점만 피하는 후보 대신 실제 파형 선분을 피하는 빈 곳을 찾는다', () {
    const bounds = Rect.fromLTWH(0, 0, 300, 250);
    const anchor = Offset(290, 130);
    const curve = [Offset(0, 95), Offset(300, 95)];
    final box = ChartAnnotationLayout.place(
      bounds: bounds,
      size: const Size(200, 60),
      anchor: anchor,
      occupied: [],
      markers: [Rect.fromCircle(center: anchor, radius: 7)],
      curves: [curve],
    )!; // 첫 위쪽 후보는 파형을 가로지르므로 다른 빈 곳을 골라야 한다
    expect(
      MotionAnnotationLayout.crosses(
        (left: box.left, bottom: box.top, width: box.width, height: box.height),
        (x: curve.first.dx, y: curve.first.dy),
        (x: curve.last.dx, y: curve.last.dy),
      ),
      isFalse,
    );
  });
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
