import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:vibration_checker/adapter/report/report_chart_renderer.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/report/chart_axes.dart';
import 'package:vibration_checker/domain/report/chart_series.dart';
import 'package:vibration_checker/domain/report/chart_peak_annotation.dart';
import 'package:vibration_checker/ui/features/result/chart_annotation_layout.dart';
import 'package:vibration_checker/ui/core/theme.dart';
import 'package:vibration_checker/ui/core/widgets/app_card.dart';

/// 작성: 2026-10-27 10:00:00 · 박건준
/// 수정: 2026-12-03 16:00:47 · Codex
/// 클래스: _ChartSize
/// 목적: 결과 화면 그래프 그림 하나에만 쓰는 치수 묶음 (dp). 다른 화면은 쓰지
///       않아 `theme.dart` 토큰으로 올리지 않는다.
abstract final class _ChartSize {
  /// 그림 한 장의 높이. 세로 눈금 라벨 7개(소음 40 ~ 54)가 16sp 로 겹치지
  /// 않는 높이다
  static const double height = 220.0;

  /// 파형 선 두께
  static const double seriesWidth = 1.5;

  /// 축 틀 · 격자 선 두께
  static const double lineWidth = 1.0;

  /// 눈금 표시선 길이
  static const double tickLength = 4.0;

  /// 눈금 표시선과 눈금 라벨 사이, 이웃 라벨 사이 최소 간격
  static const double labelGap = 4.0;

  /// 빨간 점 반지름
  static const double markerRadius = 5.0;

  /// 빨간 점 둘레 흰 테 두께. 파란 파형 위에서도 점이 갈라져 보이게 한다
  static const double markerRing = 2.0;

  /// 주석 상자 안 여백 · 모서리 둥글기 · 틀 안 여백(dp).
  static const double annotationPadding = 4.0;
  static const double annotationRadius = 4.0;
  static const double annotationInset = 2.0;
}

/// 작성: 2026-10-27 10:00:00 · 박건준
/// 클래스: _ChartEntry
/// 목적: 결과 화면에 그릴 그래프 하나의 정의. 축 사양과 카드 제목 · 빨간 점
///       설명을 묶는다.
class _ChartEntry {
  /// 그릴 축의 사양. 범위 · 시계열 · 표시점 규칙은 리포트와 같은 것을 쓴다
  final ChartAxisSpec spec;

  /// 카드 제목. 지표 줄 이름과 같은 말로 쓴다
  final String title;

  /// 그림 아래 빨간 점 설명
  final String markerNote;

  /// 작성: 2026-10-27 10:00:00 · 박건준
  /// 함수: _ChartEntry
  /// 목적: 그래프 정의를 받는다.
  /// 인자: spec, title, markerNote — 위 필드 설명을 따른다
  const _ChartEntry({
    required this.spec,
    required this.title,
    required this.markerNote,
  });
}

/// 작성: 2026-10-27 10:00:00 · 박건준
/// 수정: 2026-12-03 16:00:47 · Codex
/// 변수: _entries
/// 목적: X · Y · Z · 소음 · 속도 · 하부층 기준 위치를 같은 시간축으로 보여준다.
/// 근거: 인용 — 2026-12-03 사용자 승인 그래프 미리보기.
const List<_ChartEntry> _entries = <_ChartEntry>[
  _ChartEntry(
    spec: ReportChartAxes.x,
    title: 'X축 진동 [milli-G]',
    markerNote: '최대 진동 · 하부층 기준 위치',
  ),
  _ChartEntry(
    spec: ReportChartAxes.y,
    title: 'Y축 진동 [milli-G]',
    markerNote: '최대 진동 · 하부층 기준 위치',
  ),
  _ChartEntry(
    spec: ReportChartAxes.z,
    title: 'Z축 진동 [milli-G]',
    markerNote: 'ptp: 정속 최대 · Jptp: 가감속 최대',
  ),
  _ChartEntry(
    spec: ReportChartAxes.noise,
    title: '소음 [dBA]',
    // 소음 최대는 운행 구간 안에서 낸 값이라 구간 밖 더 큰 소리에는 찍지
    // 않는다(리포트와 같다). 그 차이를 글로 밝힌다
    markerNote: '최대 소음 · 하부층 기준 위치',
  ),
  _ChartEntry(
    spec: ReportChartAxes.speed,
    title: '속도 [m/s] · vel',
    markerNote: '운행 속도',
  ),
  _ChartEntry(
    spec: ReportChartAxes.position,
    title: '거리 [m] · pos',
    markerNote: '하부층 정지레벨 기준 위치',
  ),
];

/// 작성: 2026-10-27 10:00:00 · 박건준
/// 수정: 2026-12-03 16:13:22 · Codex
/// 클래스: ResultCharts
/// 목적: 그래프 보기 화면에 PDF 2 · 3쪽과 같은 시계열 · 세로축
///       범위(`ChartScale`) · 가로축 눈금(`ReportChartRenderer.timeWindow()`)
///       · 빨간 점(`ReportChartAxes.ptpMarkers()`)을 써서, 화면과 PDF 가 같은
///       모양 · 같은 점을 보인다. 최대 주석은 표와 같은 저장값 · 위치를 쓴다.
class ResultCharts extends StatelessWidget {
  /// 그릴 측정 결과
  final MeasurementResult result;

  /// 작성: 2026-10-27 10:00:00 · 박건준
  /// 함수: ResultCharts
  /// 목적: 그릴 측정 결과를 받는다.
  /// 인자: result — 측정 결과
  const ResultCharts({super.key, required this.result});

  /// 작성: 2026-10-27 10:00:00 · 박건준
  /// 함수: build
  /// 목적: 그래프 카드를 차례로 쌓는다(`_buildCard()`).
  /// 인자: context — 이 위젯이 어디에 놓이는지 알려주는 값
  /// 반환: 그래프 카드 묶음
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in _entries) ...[
          _buildCard(context, entry), // → 로직 이동: _buildCard()
          const SizedBox(height: AppDims.gap),
        ],
      ],
    );
  }

  /// 작성: 2026-10-27 10:00:00 · 박건준
  /// 수정: 2026-12-07 11:00:00 · Codex
  /// 함수: _buildCard
  /// 목적: 그래프 하나를 카드로 만든다. 제목 → 그림 → 빨간 점 · 가로축
  ///       설명 순서다. 시계열이 비었거나 소음 표본이 전부 미측정(0)이면
  ///       그림 대신 그렇다고 적는다 — 빈 틀만 그리면 고장으로 보인다.
  ///       눈금 숫자는 캡션 크기에 둘레 글자의 글꼴을 이어받는다 — 그림
  ///       안 글자는 `Text` 와 달리 둘레 글꼴을 스스로 따르지 않는다.
  ///       확대 · 줄바꿈한 실제 주석 높이까지 확보해 Jptp도 빠뜨리지 않는다.
  /// 인자: context — 이 위젯이 어디에 놓이는지 알려주는 값
  ///       entry — 그래프 정의
  /// 반환: 그래프 카드 위젯
  /// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
  Widget _buildCard(BuildContext context, _ChartEntry entry) {
    // → 로직 이동: ReportChartAxes.seriesOf()
    final values = ReportChartAxes.seriesOf(entry.spec, result); // 그릴 값
    final hasWaveform =
        values.isNotEmpty &&
        (!entry.spec.scale.ignoreZeros || values.any((value) => value != 0));
    // 소음 0은 미측정 표시다. 전부 0이면 비어 있는 시계열과 같이 안내한다.
    final labelStyle = DefaultTextStyle.of(
      context,
    ).style.merge(AppText.caption); // 눈금 숫자 글자 모양
    // → 로직 이동: ChartPeakAnnotation.forAxis()
    final annotations = ChartPeakAnnotation.forAxis(entry.spec, result);
    // 주석 내용과 PDF 표의 값은 같은 저장 결과에서 가져온다.
    final textScaler = MediaQuery.textScalerOf(context); // 접근성 글자 확대
    final scale = textScaler.scale(labelStyle.fontSize!) / labelStyle.fontSize!;
    // 확대 글자도 읽을 공간을 확보하며 파형의 수치 범위는 바꾸지 않는다.
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(entry.title, style: AppText.bodyBold),
          const SizedBox(height: AppDims.gap),
          if (!hasWaveform)
            Text('기록된 파형이 없습니다', style: AppText.caption)
          else ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final painter = _ResultChartPainter(
                  spec: entry.spec,
                  values: values,
                  result: result,
                  labelStyle: labelStyle,
                  textScaler: textScaler,
                  annotations: annotations,
                ); // 그림과 높이 계산이 같은 글자 · 축을 사용한다
                // → 로직 이동: _ResultChartPainter.requiredHeight()
                final height = math.max(
                  _ChartSize.height * math.max(1.0, scale),
                  painter.requiredHeight(constraints.maxWidth),
                ); // 일반 크기는 유지하고 공간 부족일 때만 늘린다 (dp)
                return SizedBox(
                  height: height,
                  width: double.infinity,
                  child: Semantics(
                    label:
                        '${entry.title}, ${annotations.map((a) => a.label).join(', ')}',
                    child: CustomPaint(
                      // → 로직 이동: _ResultChartPainter.paint()
                      painter: painter,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppDims.gap),
            Text('가로: 시간 [s] · ${entry.markerNote}', style: AppText.caption),
            if (annotations.any((a) => !a.isTransient && a.positionM == null))
              Text('최대 위치 정보가 없는 기록입니다', style: AppText.caption),
          ],
        ],
      ),
    );
  }
}

/// 작성: 2026-10-27 10:00:00 · 박건준
/// 수정: 2026-12-07 11:00:00 · Codex
/// 클래스: _ResultChartPainter
/// 목적: 그래프 한 장을 그린다. 축 범위 · 눈금 · 시계열 줄이기 · 표시점
///       자리는 모두 리포트와 같은 함수에서 받고, 여기서는 화면 좌표로 옮겨
///       그린다. 실제 글자 크기로 주석 높이를 확보하고 파형을 피하는 자리를 찾는다.
/// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
class _ResultChartPainter extends CustomPainter {
  /// 그릴 축의 사양
  final ChartAxisSpec spec;

  /// 그릴 시계열 (줄이기 전). 비어 있지 않다 — 빈 시계열은 카드가 글로
  /// 대신한다(`ResultCharts._buildCard()`)
  final List<double> values;

  /// 지표 · 구간 · 표본 주기를 가진 측정 결과
  final MeasurementResult result;

  /// 눈금 숫자 글자 모양. 캡션 크기(16sp)에 둘레 글꼴을 이어받은 것이다
  final TextStyle labelStyle;

  /// 시스템 글자 확대 비율. 캔버스 글자도 일반 Text와 같은 확대를 따른다.
  final TextScaler textScaler;

  /// PDF와 같은 지표 · 위치 · 표시점으로 만든 주석.
  final List<ChartPeakAnnotation> annotations;

  /// 작성: 2026-10-27 10:00:00 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: _ResultChartPainter
  /// 목적: 그릴 축 · 시계열 · 측정 결과 · 눈금 글자 모양을 받는다.
  /// 인자: spec, values, result, labelStyle, textScaler, annotations
  ///       — 위 필드 설명을 따른다
  _ResultChartPainter({
    required this.spec,
    required this.values,
    required this.result,
    required this.labelStyle,
    required this.textScaler,
    required this.annotations,
  }) : assert(values.isNotEmpty, '빈 시계열은 카드가 글로 대신한다');

  /// 작성: 2026-12-07 11:00:00 · Codex
  /// 함수: requiredHeight
  /// 목적: 실제 눈금 폭과 확대 글꼴로 주석을 재서 누락 없는 그림 높이를 정한다.
  /// 인자: width — 카드 안에서 그림에 주어진 가로 폭 (dp)
  /// 반환: 모든 주석 · 눈금 · 표시점의 여백을 확보할 높이 (dp)
  /// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
  double requiredHeight(double width) {
    if (annotations.isEmpty) return 0;
    var widest = 0.0; // 실제 세로 눈금의 최대 폭 (dp)
    // → 로직 이동: ChartAxisSpec.rangeFor()
    final range = spec.rangeFor(values); // 파형을 그릴 때와 같은 축
    for (final tick in range.ticks()) {
      // → 로직 이동: ReportChartRenderer.formatTick()
      // → 로직 이동: _label()
      final label = _label(
        ReportChartRenderer.formatTick(tick, range.tickStep),
      );
      // 그리기와 같은 글꼴 · 확대 비율의 눈금
      widest = math.max(widest, label.width);
      label.dispose();
    }
    // → 로직 이동: _label()
    final tick = _label('0'); // 가로 눈금 한 줄의 실제 높이 (dp)
    final tickHeight = tick.height; // 틀 위 · 아래 눈금 여백에 사용한다
    tick.dispose();
    final textWidth =
        width -
        widest -
        _ChartSize.tickLength -
        _ChartSize.labelGap -
        _ChartSize.markerRadius -
        2 * (_ChartSize.annotationInset + _ChartSize.annotationPadding);
    // 그리기에서 틀과 상자 여백을 뺀 것과 같은 줄바꿈 폭 (dp)
    final heights = <double>[]; // 각 주석의 실제 상자 높이 (dp)
    for (final annotation in annotations) {
      final label = TextPainter(
        text: TextSpan(
          text: annotation.label,
          style: labelStyle.copyWith(fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout(maxWidth: textWidth); // 글자 크기를 줄이지 않는다
      heights.add(label.height + 2 * _ChartSize.annotationPadding);
      label.dispose();
    }
    // → 로직 이동: ChartAnnotationLayout.minimumHeight()
    return ChartAnnotationLayout.minimumHeight(
          heights,
          2 * (_ChartSize.markerRadius + _ChartSize.markerRing),
        ) +
        tickHeight * 1.5 +
        _ChartSize.tickLength +
        _ChartSize.labelGap +
        2 * _ChartSize.annotationInset;
  }

  /// 작성: 2026-10-27 10:00:00 · 박건준
  /// 수정: 2026-12-07 10:46:00 · Codex
  /// 함수: paint
  /// 목적: 그래프를 그린다. 순서대로 한다.
  ///       1. 세로축 범위(`ChartAxisSpec.rangeFor()`)와 가로축 창
  ///          (`ReportChartRenderer.timeWindow()`)을 리포트와 같게 정한다.
  ///          가로축은 가장 긴 시계열 길이로 잡아 여섯 장이 같은 시간대를
  ///          그린다
  ///       2. 세로 눈금 라벨 폭만큼 왼쪽, 가로 눈금 라벨 높이만큼 아래를
  ///          비워 그림 틀을 정한다
  ///       3. 격자 → 파형(틀 안으로 자름) → 틀 → 눈금 → 값 주석 → 빨간 점
  ///       주석은 실제 그린 선분을 피하며 미측정 구간 사이를 잇지 않는다.
  /// 인자: canvas — 그리기 도구
  ///       size — 그림 자리 크기 (dp)
  /// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
  @override
  void paint(Canvas canvas, Size size) {
    // → 로직 이동: ChartAxisSpec.rangeFor()
    final range = spec.rangeFor(values); // 세로축 범위
    final valueTicks = range.ticks(); // 세로 눈금 값
    // → 로직 이동: ReportChartRenderer.timeWindow()
    final time = ReportChartRenderer.timeWindow(
      // → 로직 이동: ReportChartAxes.longestSeriesLength()
      ReportChartAxes.longestSeriesLength(result),
      result.sampleRate,
    ); // 가로축 왼쪽 끝 · 폭 · 눈금 간격 (초)
    // → 로직 이동: ReportChartRenderer.timeTicks()
    final timeTicks = ReportChartRenderer.timeTicks(time); // 가로 눈금 (초)

    final valueLabels = <TextPainter>[
      for (final tick in valueTicks)
        // → 로직 이동: ReportChartRenderer.formatTick()
        _label(ReportChartRenderer.formatTick(tick, range.tickStep)),
    ]; // 세로 눈금 라벨
    final timeLabels = <TextPainter>[
      for (final tick in timeTicks)
        // → 로직 이동: ReportChartRenderer.formatTick()
        _label(ReportChartRenderer.formatTick(tick, time.step)),
    ]; // 가로 눈금 라벨
    var widest = 0.0; // 세로 눈금 라벨 중 가장 넓은 폭 (dp)
    for (final label in valueLabels) {
      if (label.width > widest) widest = label.width;
    }
    final labelHeight = timeLabels.isEmpty
        ? 0.0
        : timeLabels.first.height; // 가로 눈금 라벨 높이 (dp)

    final plot = Rect.fromLTRB(
      widest + _ChartSize.tickLength + _ChartSize.labelGap,
      labelHeight / 2,
      size.width - _ChartSize.markerRadius,
      size.height - labelHeight - _ChartSize.tickLength - _ChartSize.labelGap,
    ); // 그림 틀. 위는 맨 위 눈금 라벨 반 줄만큼 비운다
    // 값 · 시각을 화면 자리로 옮긴다
    double yOf(double value) =>
        plot.bottom - (value - range.min) / range.span * plot.height;
    double xOf(double sec) =>
        plot.left + (sec - time.start) / time.span * plot.width;

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _ChartSize.lineWidth; // 틀 · 격자 붓

    // 1) 격자
    line.color = AppColors.border;
    for (final tick in valueTicks) {
      final y = yOf(tick); // 이 눈금의 세로 자리
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), line);
    }
    for (final tick in timeTicks) {
      final x = xOf(tick); // 이 눈금의 가로 자리
      canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), line);
    }

    // 2) 파형. 축 범위가 모든 값을 담지만 계산이 어긋나도 틀 밖으로
    // 뻗지 않게 자른다
    canvas
      ..save()
      ..clipRect(plot);
    // → 로직 이동: reduceSeriesSegments()
    final segments = reduceSeriesSegments(
      values,
      columns: math.max(1, plot.width.ceil()), // 가로 dp 한 칸에 최소 · 최대
      skipZeros: spec.scale.ignoreZeros,
    ); // 0(미측정) 구간에서 끊은 실측 구간들
    final series = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _ChartSize.seriesWidth
      ..color = AppColors.blue; // 파형 붓
    for (final segment in segments) {
      final path = Path(); // 이 구간의 꺾은선
      for (var i = 0; i < segment.length; i++) {
        final x = xOf(segment[i].index / result.sampleRate); // 가로 자리
        final y = yOf(segment[i].value); // 세로 자리
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, series);
    }
    canvas.restore();

    // 3) 틀 · 눈금 표시선
    line.color = AppColors.textSub;
    canvas.drawRect(plot, line);
    for (final tick in valueTicks) {
      final y = yOf(tick); // 이 눈금의 세로 자리
      canvas.drawLine(
        Offset(plot.left - _ChartSize.tickLength, y),
        Offset(plot.left, y),
        line,
      );
    }
    for (final tick in timeTicks) {
      final x = xOf(tick); // 이 눈금의 가로 자리
      canvas.drawLine(
        Offset(x, plot.bottom),
        Offset(x, plot.bottom + _ChartSize.tickLength),
        line,
      );
    }

    // 4) 눈금 라벨. 이웃 라벨과 겹치는 것은 건너뛴다 — 좁은 폭에서 16sp
    // 라벨이 다 들어가지 않는다
    final labelRight = plot.left - _ChartSize.tickLength - _ChartSize.labelGap;
    var lastTop = double.infinity; // 바로 앞(아래쪽)에 적은 라벨 위끝
    for (var i = 0; i < valueTicks.length; i++) {
      final label = valueLabels[i]; // 이 눈금의 라벨
      final top = yOf(valueTicks[i]) - label.height / 2; // 라벨 위끝
      if (top + label.height + _ChartSize.labelGap > lastTop) continue;
      label.paint(canvas, Offset(labelRight - label.width, top));
      lastTop = top;
    }
    final labelTop =
        plot.bottom + _ChartSize.tickLength + _ChartSize.labelGap; // 라벨 위끝
    var lastRight = double.negativeInfinity; // 바로 앞(왼쪽)에 적은 라벨 오른끝
    for (var i = 0; i < timeTicks.length; i++) {
      final label = timeLabels[i]; // 이 눈금의 라벨
      final left = xOf(timeTicks[i]) - label.width / 2; // 라벨 왼끝
      if (left < lastRight + _ChartSize.labelGap) continue;
      if (left + label.width > size.width) continue;
      label.paint(canvas, Offset(left, labelTop));
      lastRight = left + label.width;
    }
    for (final label in [...valueLabels, ...timeLabels]) {
      label.dispose(); // 글자 배치에 잡은 자원을 돌려준다
    }

    // 5) 주석을 먼저 놓고 모든 빨간 점을 마지막에 그려 가리지 않는다.
    final pointIndices = annotations.expand((a) => a.indices).toSet();
    // 같은 봉우리 · 골이 겹치면 원은 한 번만 그린다.
    final markers = <Rect>[
      for (final index in pointIndices)
        Rect.fromCircle(
          center: Offset(xOf(index / result.sampleRate), yOf(values[index])),
          radius: _ChartSize.markerRadius + _ChartSize.markerRing,
        ),
    ]; // 라벨이 피할 표시점 영역
    final occupied = <Rect>[]; // 먼저 놓은 라벨 자리
    final curves = <List<Offset>>[
      for (final segment in segments)
        [
          for (final point in segment)
            Offset(xOf(point.index / result.sampleRate), yOf(point.value)),
        ],
    ]; // 파형과 같은 축 · 같은 생략 규칙으로 만든 선분 (dp)
    for (final annotation in annotations) {
      // → 로직 이동: _drawAnnotation()
      _drawAnnotation(
        canvas,
        annotation,
        Offset(
          xOf(annotation.anchorIndex / result.sampleRate),
          yOf(values[annotation.anchorIndex]),
        ),
        plot.deflate(_ChartSize.annotationInset),
        markers,
        occupied,
        curves,
      );
    }
    for (final index in pointIndices) {
      // → 로직 이동: _drawMarker()
      _drawMarker(
        canvas,
        Offset(xOf(index / result.sampleRate), yOf(values[index])),
      );
    }
  }

  /// 수정: 2026-12-07 10:46:00 · Codex
  /// 함수: _drawAnnotation
  /// 목적: 줄바꿈 가능한 최대값 주석을 틀 안 빈 곳에 놓고 표시점에 연결한다.
  ///       `pos`로 길어진 주석도 줄바꿈하며 틀 · 다른 라벨 · 파형을 피한다.
  /// 인자: canvas — 그리기 도구, annotation — 표와 같은 값 · 위치 문구
  ///       anchor — 연결점, bounds — 주석 영역, markers — 피할 표시점들
  ///       occupied — 먼저 그린 주석 영역. 성공한 자리를 여기에 더한다.
  ///       curves — 미측정 구간을 잇지 않은 실제 파형 선분 (dp)
  /// 근거: 인용 — 2026-12-07 박건준 의견: 거리값 앞에 ptp처럼 이름 표시
  void _drawAnnotation(
    Canvas canvas,
    ChartPeakAnnotation annotation,
    Offset anchor,
    Rect bounds,
    List<Rect> markers,
    List<Rect> occupied,
    List<List<Offset>> curves,
  ) {
    final label = TextPainter(
      text: TextSpan(
        text: annotation.label,
        style: labelStyle.copyWith(
          color: AppColors.red,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout(maxWidth: bounds.width - _ChartSize.annotationPadding * 2);
    // 글자를 줄이지 않고 폭에 맞춰 줄바꿈한다.
    final size = Size(
      label.width + _ChartSize.annotationPadding * 2,
      label.height + _ChartSize.annotationPadding * 2,
    ); // 상자 크기(dp)
    // → 로직 이동: ChartAnnotationLayout.place()
    final box = ChartAnnotationLayout.place(
      bounds: bounds,
      size: size,
      anchor: anchor,
      occupied: occupied,
      markers: markers,
      curves: curves,
      preferBelow: annotation.isTransient,
    ); // 다른 주석 · 표시점을 피한 자리
    if (box != null) {
      occupied.add(box);
      final edge = Offset(
        anchor.dx.clamp(box.left, box.right).toDouble(),
        anchor.dy.clamp(box.top, box.bottom).toDouble(),
      ); // 상자에서 가장 가까운 점
      canvas.drawLine(
        anchor,
        edge,
        Paint()
          ..color = AppColors.red
          ..strokeWidth = _ChartSize.lineWidth,
      );
      final rounded = RRect.fromRectAndRadius(
        box,
        const Radius.circular(_ChartSize.annotationRadius),
      ); // 주석 바탕
      canvas.drawRRect(rounded, Paint()..color = AppColors.bg);
      canvas.drawRRect(
        rounded,
        Paint()
          ..color = AppColors.red
          ..style = PaintingStyle.stroke
          ..strokeWidth = _ChartSize.lineWidth,
      );
      label.paint(
        canvas,
        box.topLeft +
            const Offset(
              _ChartSize.annotationPadding,
              _ChartSize.annotationPadding,
            ),
      );
    }
    label.dispose();
  }

  /// 작성: 2026-10-27 10:00:00 · 박건준
  /// 함수: _drawMarker
  /// 목적: 표시점 하나를 흰 테를 두른 빨간 원으로 찍는다.
  /// 인자: canvas — 그리기 도구
  ///       center — 점 중심 (dp)
  void _drawMarker(Canvas canvas, Offset center) {
    canvas
      ..drawCircle(
        center,
        _ChartSize.markerRadius + _ChartSize.markerRing,
        Paint()..color = AppColors.bg,
      )
      ..drawCircle(
        center,
        _ChartSize.markerRadius,
        Paint()..color = AppColors.red,
      );
  }

  /// 작성: 2026-10-27 10:00:00 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: _label
  /// 목적: 눈금 라벨 글자 하나를 잴 수 있게 준비한다. 캡션 크기(16sp)다 —
  ///       현장 사용자 기준 캡션 하한이다.
  /// 인자: text — 적을 글자
  /// 반환: 크기를 잰 글자 그리기 도구
  TextPainter _label(String text) => TextPainter(
    text: TextSpan(text: text, style: labelStyle),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  /// 작성: 2026-10-27 10:00:00 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: shouldRepaint
  /// 목적: 그릴 결과 · 축 · 글자 모양이 바뀌었을 때만 다시 그린다.
  /// 인자: oldDelegate — 앞서 그린 그리기 도구
  /// 반환: 다시 그려야 하면 true
  @override
  bool shouldRepaint(_ResultChartPainter oldDelegate) =>
      oldDelegate.result != result ||
      oldDelegate.spec != spec ||
      oldDelegate.values != values ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.textScaler != textScaler;
}
