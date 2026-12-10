import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:vibration_checker/adapter/report/report_chart_page.dart';
import 'package:vibration_checker/adapter/report/report_chart_renderer.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/chart_series.dart';
import 'package:vibration_checker/domain/report/motion_annotation_layout.dart';
import 'package:vibration_checker/domain/report/motion_chart_annotation.dart';
import 'package:vibration_checker/domain/report/report_chart_page_layout.dart';
import 'package:vibration_checker/domain/report/report_layout.dart';

import '../../support/motion_report_records.dart';
import '../../support/pdf_probe.dart';

/// 작성: 2026-12-06 19:04:54 · Codex
/// 수정: 2026-12-10 09:35:29 · Codex
/// 함수: main
/// 목적: 길어진 `pos` 라벨도 상승 · 하강 · 오른쪽 peak에서 틀과 파형을 피한다.
///       기존 세로선과 음수 속도 연결점 · total 배치도 유지해야 한다.
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (down, nearEnd) in [
    (false, false),
    (true, false),
    (false, true),
    (true, true),
  ]) {
    test('${down ? '하강' : '상승'} · 끝 peak $nearEnd 라벨의 경계 · 파형 · 겹침', () async {
      final base = motionReportRecord(downward: down); // 기존 가상 운행 계산
      final result = nearEnd
          ? base.copyWith(
              accelSeries: [
                for (var i = 0; i < base.accelSeries.length; i++)
                  i == base.accelSeries.length - 1 ? -1.0 : 0.0,
              ],
            )
          : base; // 배치 경계 검사만 위해 가속도 최대를 오른쪽 끝에 둔다
      final document = PdfDocument(); // 실제 PDF 문서
      final loaded = await ReportChartPageRenderer.load(document);
      final page = PdfPage(document);
      final canvas = page.getGraphics();
      final axes = ReportChartPageRenderer.pages.first.axes;
      final slots = ReportChartPageLayout.slots;
      for (var i = 0; i < axes.length; i++) {
        loaded.chartRenderer.draw(
          canvas,
          spec: axes[i],
          box: slots[i],
          result: result,
        );
      }
      final labels = loaded.chartRenderer.drawMotionAnnotations(
        canvas,
        result: result,
        axes: axes,
        boxes: slots,
      );
      expect(labels, hasLength(4)); // 동시 위치 · 전체 거리 · 최대속도 · peak
      final plan = MotionChartAnnotation.from(result); // 동일 표본의 예상 문구
      expect(
        labels.singleWhere((l) => l.text.startsWith('pos ')).text,
        'pos ${plan.positionAtPeak!.toStringAsFixed(1)}m',
      );
      final time = ReportChartRenderer.timeWindow(
        ReportChartAxes.longestSeriesLength(result),
        result.sampleRate,
      );
      for (var i = 0; i < 3; i++) {
        final slot = slots[i];
        final values = ReportChartAxes.seriesOf(axes[i], result);
        final range = axes[i].rangeFor(values);
        final left = ReportLayout.xToPoints(slot.x);
        final right = ReportLayout.xToPoints(slot.x + slot.width);
        final bottom = ReportLayout.yToPoints(slot.y + slot.height);
        final top = ReportLayout.yToPoints(slot.y);
        final curve = [
          for (final p in reduceSeries(values, columns: slot.width))
            (
              x:
                  left +
                  (right - left) *
                      (p.index / result.sampleRate - time.start) /
                      time.span,
              y: bottom + (top - bottom) * (p.value - range.min) / range.span,
            ),
        ];
        final onAxis = labels.where((l) => l.axis == axes[i].key).toList();
        for (final label in onAxis) {
          final box = label.box;
          expect(box.left, greaterThanOrEqualTo(left));
          expect(box.left + box.width, lessThanOrEqualTo(right));
          expect(box.bottom, greaterThanOrEqualTo(bottom));
          expect(box.bottom + box.height, lessThanOrEqualTo(top));
          for (var k = 1; k < curve.length; k++) {
            expect(
              MotionAnnotationLayout.crosses(box, curve[k - 1], curve[k]),
              isFalse,
            );
          }
          for (final other in onAxis) {
            if (identical(label, other) || label == other) continue;
            expect(MotionAnnotationLayout.overlaps(box, other.box), isFalse);
          }
        }
        if (down && axes[i].key == 'vel') {
          final actual = onAxis.single.anchor.y;
          final zero = bottom + (top - bottom) * (0 - range.min) / range.span;
          expect(actual, lessThan(zero), reason: '라벨 문구는 크기, 점은 음수 곡선 위');
        }
        if (down && !nearEnd && axes[i].key == 'pos') {
          final total = onAxis.singleWhere((l) => l.text.endsWith(' total'));
          expect(
            total.box.left + total.box.width,
            closeTo(right - ReportChartRenderer.labelInset, .001),
          );
          expect(
            total.box.bottom + total.box.height,
            closeTo(top - ReportChartRenderer.labelInset, .001),
          );
        }
      }
      final x =
          ReportLayout.xToPoints(slots[0].x) +
          ReportLayout.lengthToPoints(slots[0].width) *
              (plan.peakTimeSec! - time.start) /
              time.span;
      final y1 = ReportLayout.yToPoints(slots[0].y);
      final y2 = ReportLayout.yToPoints(slots[2].y + slots[2].height);
      final stream = pdfChartStreams(await document.save()).single;
      expect(
        RegExp('$markerColorOperand rg').allMatches(stream),
        hasLength(down ? 7 : 8),
        reason: '라벨 4개와 상승 점 4개 / 하강 점 3개. 하강 total 점은 없다',
      );
      final lines = RegExp(r'([-\d.]+) ([-\d.]+) m\s+([-\d.]+) ([-\d.]+) l')
          .allMatches(stream)
          .where(
            (m) =>
                (double.parse(m[1]!) - x).abs() < .001 &&
                (double.parse(m[3]!) - x).abs() < .001 &&
                (double.parse(m[2]!) - y1).abs() < .001 &&
                (double.parse(m[4]!) - y2).abs() < .001,
          );
      expect(lines, hasLength(1), reason: 'pos 위부터 acc 아래까지 같은 시간의 실선 1개');
    });
  }
}
