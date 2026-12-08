import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:vibration_checker/adapter/report/report_chart_page.dart';
import 'package:vibration_checker/adapter/report/report_chart_renderer.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/chart_description.dart';
import 'package:vibration_checker/domain/report/motion_chart_annotation.dart';
import 'package:vibration_checker/domain/report/report_chart_page_layout.dart';
import 'package:vibration_checker/domain/report/report_layout.dart';

import '../../support/motion_report_records.dart';

/// 작성: 2026-12-08 13:18:00 · Codex
/// 함수: main
/// 목적: PDF 설명이 앱 공통 원문과 같고 시간축·다음 그래프·세로선을 피하는지 검사한다.
///       상승·하강과 좌측·중앙·우측 peak를 실제 글꼴의 경계로 확인한다.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('설명 원문은 여섯 축에만 있고 기존 앱 문구를 유지한다', () {
    expect(
      [
        for (final spec in [
          ReportChartAxes.speed,
          ReportChartAxes.position,
          ReportChartAxes.x,
          ReportChartAxes.y,
          ReportChartAxes.z,
          ReportChartAxes.noise,
        ])
          ChartDescription.forAxis(spec),
      ],
      [
        '가로: 시간 [s] · 운행 속도',
        '가로: 시간 [s] · 하부층 정지레벨 기준 위치',
        '가로: 시간 [s] · 최대 진동 · 하부층 기준 위치',
        '가로: 시간 [s] · 최대 진동 · 하부층 기준 위치',
        '가로: 시간 [s] · ptp: 정속 최대 · Jptp: 가감속 최대',
        '가로: 시간 [s] · 최대 소음 · 하부층 기준 위치',
      ],
    );
    expect(ChartDescription.forAxis(ReportChartAxes.accel), isNull);
    expect(ChartDescription.forAxis(ReportChartAxes.jerk), isNull);
  });
  for (final downward in [false, true]) {
    for (final fraction in [0.0, 0.25, 0.5, 0.75, 1.0]) {
      test('PDF 설명 경계·세로선 회피: 하강 $downward / peak $fraction', () async {
        final base = motionReportRecord(downward: downward);
        final index = ((base.accelSeries.length - 1) * fraction).round();
        final result = base.copyWith(
          accelSeries: [
            for (var i = 0; i < base.accelSeries.length; i++)
              i == index ? -1.0 : 0.0,
          ],
        ); // 위치·속도는 그대로, 세로선 시각만 경계 조건에 놓는다
        final original = result.toMap(); // 표현 과정이 측정값을 바꾸지 않아야 한다
        final document = PdfDocument();
        final renderer = await ReportChartPageRenderer.load(document);
        final canvas = PdfPage(document).getGraphics();
        final time = ReportChartRenderer.timeWindow(
          ReportChartAxes.longestSeriesLength(result),
          result.sampleRate,
        );
        final peakTime = MotionChartAnnotation.from(result).peakTimeSec!;
        for (final plan in ReportChartPageRenderer.pages) {
          for (var i = 0; i < plan.axes.length; i++) {
            final spec = plan.axes[i]; // 현재 쪽의 실제 축
            final slot = ReportChartPageLayout.slots[i];
            // → 로직 이동: ReportChartRenderer.drawDescription()
            final drawn = renderer.chartRenderer.drawDescription(
              canvas,
              spec: spec,
              box: slot,
              result: result,
            );
            if (spec.key == 'acc' || spec.key == 'jerk') {
              expect(drawn, isNull);
              continue;
            }
            expect(drawn!.text, ChartDescription.forAxis(spec));
            final box = drawn.box; // PDF에 실제 그린 글자 경계(pt)
            final left = ReportLayout.xToPoints(slot.x);
            final right = ReportLayout.xToPoints(slot.x + slot.width);
            final bottom = ReportLayout.yToPoints(slot.y + slot.height);
            expect(box.left, greaterThanOrEqualTo(left));
            expect(box.left + box.width, lessThanOrEqualTo(right + 1e-8));
            final axisBottom =
                bottom -
                ReportChartRenderer.tickLength -
                ReportChartRenderer.tickLabelGap -
                ReportChartRenderer.tickLabelSize -
                ReportChartRenderer.axisLabelGap -
                ReportChartRenderer.axisLabelSize;
            expect(box.bottom + box.height, lessThan(axisBottom - 2));
            final nextTop = i < 3
                ? ReportLayout.yToPoints(ReportChartPageLayout.slots[i + 1].y)
                : ReportLayout.yToPoints(3000);
            expect(box.bottom, greaterThan(nextTop + 10));
            if (spec.key == 'pos' || spec.key == 'vel') {
              final guideX =
                  left + (peakTime - time.start) / time.span * (right - left);
              final gap = ReportLayout.lengthToPoints(
                ReportChartPageLayout.descriptionGuideGap,
              );
              expect(
                box.left >= guideX + gap - 1e-8 ||
                    box.left + box.width <= guideX - gap + 1e-8,
                isTrue,
              );
            }
          }
        }
        expect(result.toMap(), original);
      });
    }
  }
}
