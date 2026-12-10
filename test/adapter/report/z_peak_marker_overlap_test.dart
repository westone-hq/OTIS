import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:vibration_checker/adapter/report/report_chart_renderer.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/report_chart_page_layout.dart';
import 'package:vibration_checker/domain/report/report_layout.dart';

import '../../support/pdf_probe.dart';
import '../../support/z_peak_label_record.dart';

/// 작성: 2026-12-10 10:37:23 · Codex
/// 함수: main
/// 목적: 뒤에 그리는 Jptp 점까지 포함해 Z의 두 라벨이 네 점을 모두 피하는지
///       실제 PDF 그리기 결과의 상자로 검사한다.
/// 근거: 인용 — 2026-12-10 사용자 요청: Z 빨간 점이 pos 글자를 가리지 않게 배치
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Z ptp·Jptp 라벨은 나중에 그리는 점을 포함한 네 점 모두를 피한다', () async {
    final result = zPeakLabelRecord(); // 현장 배치 재현 입력
    final saved = jsonEncode(result.toMap()); // 표시 전 저장값
    final document = PdfDocument();
    final font = PdfTtfFont(
      document,
      await rootBundle.load(ReportLayout.regularFontAsset),
    );
    final bold = PdfTtfFont(
      document,
      await rootBundle.load(ReportLayout.boldFontAsset),
    );
    final page = PdfPage(document);
    final slot = ReportChartPageLayout.slots[2]; // 3쪽 Z 자리
    ReportChartRenderer(font: font, labelFont: bold).draw(
      page.getGraphics(),
      spec: ReportChartAxes.z,
      box: slot,
      result: result,
    );
    final labels = labelBoxes(pdfChartStreams(await document.save()).single);
    expect(labels, hasLength(2));
    final range = ReportChartAxes.z.rangeFor(result.zSeries);
    final time = ReportChartRenderer.timeWindow(
      result.zSeries.length,
      result.sampleRate,
    );
    final left = ReportLayout.xToPoints(slot.x);
    final bottom = ReportLayout.yToPoints(slot.y + slot.height);
    final width = ReportLayout.xToPoints(slot.width);
    final height = slot.height * ReportLayout.ptPerPxY;
    final pairs = ReportChartAxes.verticalPairs(result.zSeries, result)!;
    const ring =
        ReportChartRenderer.markerRadius + ReportChartRenderer.markerRingWidth;
    for (final index in [
      pairs.steady!.high,
      pairs.steady!.low,
      pairs.transient!.high,
      pairs.transient!.low,
    ]) {
      final x =
          left + width * (index / result.sampleRate - time.start) / time.span;
      final y =
          bottom + height * (result.zSeries[index] - range.min) / range.span;
      for (final label in labels) {
        final overlaps =
            label.left < x + ring &&
            x - ring < label.left + label.width &&
            label.bottom < y + ring &&
            y - ring < label.bottom + label.height;
        expect(overlaps, isFalse, reason: '라벨 $label / 빨간 점 index=$index');
      }
    }
    expect(jsonEncode(result.toMap()), saved, reason: '표시 위치만 바뀌고 데이터는 유지');
  });
}
