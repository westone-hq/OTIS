import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:vibration_checker/adapter/report/report_chart_renderer.dart';
import 'package:vibration_checker/domain/analysis/motion_zones.dart';
import 'package:vibration_checker/domain/analysis/travel_window.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/chart_peak_annotation.dart';
import 'package:vibration_checker/domain/report/chart_position_label.dart';
import 'package:vibration_checker/domain/report/report_chart_page_layout.dart';
import 'package:vibration_checker/domain/report/report_layout.dart';
import 'package:vibration_checker/domain/report/report_metrics.dart';

import '../../support/pdf_probe.dart';
import '../../support/reference_records.dart';

/// 작성: 2026-12-07 11:16:07 · Codex
/// 수정: 2026-12-08 11:07:57 · Codex
/// 함수: _edgeRecord
/// 목적: ptp · Jptp · 소음 최대가 오른쪽 끝에 모인 배치 경계를 재현한다.
/// 인자: base — 시계열 길이 · 표본 속도를 유지할 기준 기록
/// 반환: 배치 검사 전용 가상 기록. 제품의 계산 결과를 덮어쓰지 않는다.
/// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
MeasurementResult _edgeRecord(MeasurementResult base) {
  final count = base.xSeries.length; // 공통 시간축 길이를 유지한다
  final wave = List.generate(count, (i) => i.isEven ? 1.0 : -1.0);
  // 봉우리 바로 옆 골을 갖는 시험 파형
  wave[count - 12] = 9;
  wave[count - 8] = 12;
  final legacy = MeasurementResult.fromMap(
    base.toMap()..remove('movingAnalysis'),
  );
  // 수동 파형 배치 시험은 저장된 실제 peak를 상속하지 않는 구버전 형식이다.
  return legacy.copyWith(
    xSeries: wave,
    ySeries: wave,
    zSeries: wave,
    noiseSeries: [for (var i = 0; i < count; i++) i == count - 1 ? 55.0 : 40.0],
    xPtp: 13,
    yPtp: 13,
    zPtp: 10,
    zJptp: 13,
    noiseMax: 55,
    xA95: 4,
    yA95: 4,
    zA95: 4,
    xPtpPositionM: 1234567.8,
    yPtpPositionM: 1234567.8,
    zPtpPositionM: 1234567.8,
    noiseMaxPositionM: 1234567.8,
    travelWindow: TravelWindow(
      startIndex: 0,
      endIndex: count - 1,
      startSec: 0,
      endSec: (count - 1) / base.sampleRate,
      startM: 0,
      endM: base.distance!,
    ),
    motionZones: MotionZones(
      runStartIndex: 0,
      runEndIndex: count - 1,
      steadyStartIndex: count - 20,
      steadyEndIndex: count - 10,
      sampleRate: base.sampleRate,
    ),
  );
}

/// 작성: 2026-12-07 11:16:07 · Codex
/// 수정: 2026-12-08 11:07:57 · Codex
/// 함수: main
/// 목적: 2쪽 위치 문구 · 앱/표 일치 · 결측 호환과 긴 라벨의 실제 배치를 검사한다.
/// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final base = assembleRecord(rideReferencePath).result!; // 기존 실측 조립 경로
  final axes = [
    ReportChartAxes.x,
    ReportChartAxes.y,
    ReportChartAxes.z,
    ReportChartAxes.noise,
  ];
  // PDF 2쪽의 네 축 순서
  test('앱 · 1쪽 표 · 2쪽은 같은 저장 위치와 반올림을 사용한다', () {
    for (final position in [0.0, 0.94, 1.75, 1234567.8]) {
      final result = base.copyWith(
        xPtpPositionM: position,
        yPtpPositionM: position,
        zPtpPositionM: position,
        noiseMaxPositionM: position,
      ); // 같은 저장 위치를 사용하는 표현 경로를 대조한다
      final metrics = ReportMetrics.from(result); // 1쪽 표
      final rows = [metrics.xMax, metrics.yMax, metrics.zMax, metrics.noiseMax];
      // 그래프 순서에 맞춘 1쪽 행
      for (var i = 0; i < axes.length; i++) {
        final prefix = i == 3
            ? '최대 ${rows[i].display}'
            : ReportChartRenderer.ptpLabel(rows[i].value!);
        // 기존 PDF 최대값 표기는 유지한다
        final pdf = ReportChartRenderer.peakLabel(prefix, position); // 2쪽 문구
        final app = ChartPeakAnnotation.forAxis(axes[i], result).first.label;
        // Jptp가 아닌 앱 최대 주석
        expect(pdf, app);
        expect(pdf, endsWith(', ${ChartPositionLabel.format(position)}'));
        expect(
          rows[i].remarkLines!.join(' '),
          contains('${position.toStringAsFixed(1)}m에서'),
        );
      }
    }
  });
  test('위치 없는 과거 기록 · 음수 · 비유한 위치는 기존 값 문구만 남긴다', () {
    for (final position in [null, -1.0, double.nan, double.infinity]) {
      for (final text in ['ptp 2.9milli-G', '최대 55.0dBA']) {
        expect(ReportChartRenderer.peakLabel(text, position), text);
      }
    }
    expect(ReportChartRenderer.jptpLabel(6.2), 'Jptp 6.2milli-G');
    expect(
      ReportChartRenderer.peakLabel(ReportChartRenderer.ptpLabel(648.9), 0.9),
      'ptp 649milli-G, pos 0.9m',
      reason: '기존 PDF 큰 진동값의 정수 표기는 유지한다',
    );
  });
  for (final edge in [false, true]) {
    test('실제 2쪽 라벨 경계 · Z 주석 분리 · A95 회피: 끝 peak $edge', () async {
      final result = edge ? _edgeRecord(base) : base; // 실제 기록 또는 끝점 경계
      final before = jsonEncode(result.toMap()); // 그리기 전 저장 데이터
      for (var i = 0; i < axes.length; i++) {
        final document = PdfDocument(); // 차트 한 개의 실제 그리기 명령
        final font = PdfTtfFont(
          document,
          await rootBundle.load(ReportLayout.regularFontAsset),
        );
        // 제품과 같은 눈금 글꼴
        final bold = PdfTtfFont(
          document,
          await rootBundle.load(ReportLayout.boldFontAsset),
        );
        // 제품과 같은 굵은 peak 글꼴
        final renderer = ReportChartRenderer(font: font, labelFont: bold);
        // 제품 렌더러를 직접 실행한다
        final page = PdfPage(document); // PDF 한 쪽
        final slot = ReportChartPageLayout.slots[i]; // 해당 축의 실제 서식 자리
        renderer.draw(
          page.getGraphics(),
          spec: axes[i],
          box: slot,
          result: result,
        );
        final boxes = labelBoxes(pdfChartStreams(await document.save()).single);
        // 실제로 그린 빨간 테두리의 라벨 상자
        expect(boxes, hasLength(i == 2 ? 2 : 1));
        final frame = (
          left: ReportLayout.xToPoints(slot.x),
          right: ReportLayout.xToPoints(slot.x + slot.width),
          bottom: ReportLayout.yToPoints(slot.y + slot.height),
          top: ReportLayout.yToPoints(slot.y),
        ); // 같은 PDF 좌표계의 축 틀
        for (final box in boxes) {
          expect(box.left, greaterThanOrEqualTo(frame.left));
          expect(box.left + box.width, lessThanOrEqualTo(frame.right));
          expect(box.bottom, greaterThanOrEqualTo(frame.bottom));
          expect(box.bottom + box.height, lessThanOrEqualTo(frame.top));
        }
        if (boxes.length == 2) expect(_overlaps(boxes[0], boxes[1]), isFalse);
        if (i == 3) continue;
        final values = ReportChartAxes.seriesOf(axes[i], result); // 그린 파형
        final range = axes[i].rangeFor(values); // 제품과 같은 축 범위
        final a95 = ReportChartAxes.a95Of(axes[i], result)!; // 저장된 점선 기준
        final time = ReportChartRenderer.timeWindow(
          ReportChartAxes.longestSeriesLength(result),
          result.sampleRate,
        );
        // 여덟 차트의 공통 시간축
        final right =
            frame.left +
            (frame.right - frame.left) *
                (result.travelWindow!.endSec - time.start) /
                time.span;
        // 운행 구간 점선 끝
        final pair = ReportChartAxes.ptpMarkers(axes[i], values, result)!;
        // 실제로 그린 정속 최대 표시점
        final transient = i == 2
            ? ReportChartAxes.verticalPairs(values, result)?.transient
            : null; // Z의 가감속 표시점도 A95가 피한다
        const ring =
            ReportChartRenderer.markerRadius +
            ReportChartRenderer.markerRingWidth; // 흰 테를 포함한 외경의 절반
        final occupied = <ChartRect>[
          ...boxes,
          for (final at in <int>{
            pair.high,
            pair.low,
            if (transient != null) ...[transient.high, transient.low],
          })
            (
              left:
                  frame.left +
                  (frame.right - frame.left) *
                      (at / result.sampleRate - time.start) /
                      time.span -
                  ring,
              bottom:
                  frame.bottom +
                  (frame.top - frame.bottom) *
                      (values[at] - range.min) /
                      range.span -
                  ring,
              width: 2 * ring,
              height: 2 * ring,
            ),
        ]; // 제품 렌더러와 같이 글자 상자 · 모든 표시점을 함께 피한다
        final label = ReportChartRenderer.placeA95Label(
          frame: frame,
          spanRight: right,
          upperY:
              frame.bottom +
              (frame.top - frame.bottom) * (a95 / 2 - range.min) / range.span,
          lowerY:
              frame.bottom +
              (frame.top - frame.bottom) * (-a95 / 2 - range.min) / range.span,
          width:
              font.stringMetrics('A95').advanceWidth *
              ReportChartRenderer.tickLabelSize,
          avoid: occupied,
        ); // 그린 peak 상자를 피하는 A95 글자 자리
        expect(occupied.any((box) => _overlaps(box, label)), isFalse);
      }
      expect(jsonEncode(result.toMap()), before);
    });
  }
  test('긴 두 peak 라벨이 A95의 기존 네 후보를 모두 막아도 빈 곳을 찾는다', () {
    final occupied = <ChartRect>[
      (left: 180, bottom: 125, width: 70, height: 23),
      (left: 180, bottom: 158, width: 70, height: 23),
    ]; // 길어진 ptp와 Jptp가 점선 끝 위아래를 차지한 경우
    final label = ReportChartRenderer.placeA95Label(
      frame: (left: 50, bottom: 100, right: 250, top: 200),
      spanRight: 240,
      upperY: 160,
      lowerY: 140,
      width: 9,
      avoid: occupied,
    ); // 틀 안의 다른 빈 곳으로 옮겨야 한다
    expect(occupied.any((box) => _overlaps(box, label)), isFalse);
  });
}

/// 작성: 2026-12-07 11:16:07 · Codex
/// 함수: _overlaps
/// 목적: 실제 PDF 라벨이 공유하는 좌표계에서 겹침을 확인한다.
/// 인자: a, b — PDF 포인트 단위 상자
/// 반환: 변만 닿으면 false, 면적이 겹치면 true
bool _overlaps(ChartRect a, ChartRect b) =>
    a.left < b.left + b.width &&
    b.left < a.left + a.width &&
    a.bottom < b.bottom + b.height &&
    b.bottom < a.bottom + a.height;
