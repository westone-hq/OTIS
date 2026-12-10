import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/report/report_layout.dart';
import 'package:vibration_checker/ui/features/result/result_charts.dart';

import '../../../support/z_peak_label_record.dart';

/// 작성: 2026-12-10 10:37:23 · Codex
/// 클래스: _LabelCanvas
/// 목적: 제품 painter가 실제로 그리는 라벨·점 영역만 수집한다. 글자나 배치를
///       대신 계산하지 않고 제품의 paint()를 그대로 실행한다.
/// 근거: 인용 — 2026-12-10 사용자 요청: Z 빨간 점이 pos 글자를 가리지 않게 배치
class _LabelCanvas implements ui.Canvas {
  final labels = <Rect>[]; // 흰 라벨 채움 영역
  final markers = <Rect>[]; // 흰 테를 포함한 네 표시점

  /// 작성: 2026-12-10 10:37:23 · Codex
  /// 함수: drawRRect
  /// 목적: 제품이 고른 라벨 자리를 기록한다.
  /// 인자: rrect, paint — 실제 그림 인자
  @override
  void drawRRect(RRect rrect, Paint paint) {
    if (paint.style == PaintingStyle.fill) labels.add(rrect.outerRect);
  }

  /// 작성: 2026-12-10 10:37:23 · Codex
  /// 함수: drawCircle
  /// 목적: 빨간 점을 둘러싼 흰 테의 자리까지 기록한다.
  /// 인자: c, radius, paint — 실제 그림 인자
  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    if (radius > 5) markers.add(Rect.fromCircle(center: c, radius: radius));
  }

  /// 작성: 2026-12-10 10:37:23 · Codex
  /// 함수: noSuchMethod
  /// 목적: 라벨과 점 이외의 그리기는 기록하지 않는다.
  /// 인자: invocation — 검사 대상 밖의 캔버스 호출
  /// 반환: 없음
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// 작성: 2026-12-10 10:37:23 · Codex
/// 함수: main
/// 목적: 앱의 실제 Z painter가 좁은 화면·큰 글씨에서도 네 점 위에 라벨을
///       놓지 않는지 확인한다. 앱 계산과 배치는 변경하지 않는다.
/// 근거: 인용 — 2026-12-10 사용자 요청: Z 빨간 점이 pos 글자를 가리지 않게 배치
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final family in ['Roboto', 'FlutterTest']) {
      await (FontLoader(family)
            ..addFont(rootBundle.load(ReportLayout.regularFontAsset))
            ..addFont(rootBundle.load(ReportLayout.boldFontAsset)))
          .load();
    }
  });
  for (final width in [320.0, 360.0, 412.0]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('앱 Z 네 점과 두 라벨 분리: 폭$width 글씨$scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 10000);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(fontFamily: 'Roboto'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ResultCharts(result: zPeakLabelRecord()),
              ),
            ),
          ),
        );
        final found = find.byType(CustomPaint).evaluate().singleWhere((e) {
          final p = (e.widget as CustomPaint).painter;
          return p != null &&
              p.runtimeType.toString().contains('ResultChartPainter') &&
              (p as dynamic).spec.key == 'z';
        });
        final p = (found.widget as CustomPaint).painter!;
        final canvas = _LabelCanvas();
        p.paint(canvas, (found.renderObject! as RenderBox).size);
        expect(canvas.labels, hasLength(2));
        expect(canvas.markers, hasLength(4));
        for (final label in canvas.labels) {
          expect(canvas.markers.any(label.overlaps), isFalse);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
