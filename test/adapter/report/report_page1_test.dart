import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:vibration_checker/adapter/report/report_page1.dart';
import 'package:vibration_checker/adapter/report/report_text.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/report/report_layout.dart';
import 'package:vibration_checker/domain/report/report_metrics.dart';
import 'package:vibration_checker/domain/report/report_page1_layout.dart';
import 'package:vibration_checker/domain/session/site_info.dart';

/// 작성: 2026-09-16 09:12:40 · 박건준
/// 변수: _outputPath
/// 목적: 만들어 낸 1쪽을 남겨 둘 자리. 표와 신호등이 서식 위에 제대로
///       얹혔는지는 숫자로 재기 어려워 눈으로 열어 봐야 한다. 시험이
///       끝나도 지우지 않는 이유가 그것이다.
const _outputPath = 'build/report_page1_test.pdf';

/// 클래스: _RecordingTextWriter
/// 목적: 실제 PDF를 그리면서 설명 문구와 글자 크기를 함께 기록한다.
class _RecordingTextWriter extends ReportTextWriter {
  /// 그린 문구와 설계 좌표 · 글자 크기.
  final calls = <({String text, num x, num y, num size})>[];

  /// 함수: _RecordingTextWriter
  /// 목적: 제품과 같은 글꼴로 그리는 기록기를 만든다.
  _RecordingTextWriter(ReportTextWriter source)
    : super(regular: source.regular, bold: source.bold);

  /// 함수: drawAt
  /// 목적: 실제 출력 요청을 보존하고 제품 글자 출력에도 그대로 전달한다.
  @override
  void drawAt(
    PdfGraphics canvas, {
    required num xPx,
    required num yPx,
    required String text,
    required num sizePx,
    required LayoutAlign align,
    required LayoutWeight weight,
    required int color,
    num? maxWidthPx,
  }) {
    calls.add((text: text, x: xPx, y: yPx, size: sizePx));
    super.drawAt(
      canvas,
      xPx: xPx,
      yPx: yPx,
      text: text,
      sizePx: sizePx,
      align: align,
      weight: weight,
      color: color,
      maxWidthPx: maxWidthPx,
    );
  }
}

/// 작성: 2026-09-16 09:12:40 · 박건준
/// 함수: _result
/// 목적: 1쪽을 그려 보려고 만드는 측정 결과. 지금 값을 낼 수 있는 두
///       지표만 채우고 나머지는 비운다 — 실제 측정이 지금 그렇다.
/// 반환: 1쪽 렌더링에 넣을 측정 결과
MeasurementResult _result() {
  return MeasurementResult(
    id: '20260915-130837',
    jobNo: '2025F 1234R01',
    siteName: '럭키종합건설/송정동근생',
    bottomFloor: 1,
    topFloor: 8,
    direction: '하부에서 상부로',
    dateTime: DateTime(2026, 1, 14, 11, 3, 59),
    maxSpeed: 1.743390961,
    distance: 57.093948064,
    xSeries: const <double>[],
    ySeries: const <double>[],
    zSeries: const <double>[],
    noiseSeries: const <double>[],
    positionSeries: const <double>[],
    speedSeries: const <double>[],
    accelSeries: const <double>[],
    jerkSeries: const <double>[],
  );
}

/// 작성: 2026-10-11 19:15:25 · 박건준
/// 함수: _siteResult
/// 목적: 현장 정보 새 항목을 모두 채운 측정 결과를 만든다.
/// 인자: loadUnit — 하중 단위
///       analysisType — 해석 종류
///       model — 기종
/// 반환: 머리말 문구를 볼 측정 결과
MeasurementResult _siteResult({
  String loadUnit = 'kg',
  String analysisType = '층간 시험',
  String model = 'Gen2',
}) {
  return _result().copyWith(
    address: '덕양구 오금동, 고양시, 경기도',
    postalCode: '10575',
    model: model,
    load: 2000.0,
    loadUnit: loadUnit,
    analysisType: analysisType,
    engineerName: '홍길동',
  );
}

/// 작성: 2026-09-16 09:12:40 · 박건준
/// 수정: 2026-12-03 16:00:47 · Codex
/// 함수: main
/// 목적: 1쪽 렌더링을 시험한다. 자리가 맞는지는 `ReportLayout` 과 대조하는
///       `report_layout_test.dart` 가 맡으므로, 여기서는 PDF 가 실제로
///       만들어지는지, 디버그 모드가 제품 흐름에 섞이지 않는지, 머리말
///       칸마다 찍을 문구가 맞는지 본다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReportPage1Renderer', () {
    test('소음·XYZ 최대 설명은 각 위치를 같은 크기로 두 줄 표시하고 열을 넘지 않는다', () async {
      final result = _siteResult().copyWith(
        noiseMax: 68.9,
        noiseMaxPositionM: 7.25,
        xPtp: 12.2,
        yPtp: 13.3,
        zPtp: 24.4,
        xPtpPositionM: 5.46,
        yPtpPositionM: 12.34,
        zPtpPositionM: 12345.67,
      );
      final document = PdfDocument();
      final loaded = await ReportPage1Renderer.load(document);
      final writer = _RecordingTextWriter(loaded.textWriter);
      ReportPage1Renderer(
        document: document,
        background: loaded.background,
        headerLogo: loaded.headerLogo,
        textWriter: writer,
      ).draw(result: result);
      final sizes = <num>{};
      for (final entry in [
        (ReportPage1Layout.noiseMaxY, '7.3', '소음'),
        (ReportPage1Layout.xMaxY, '5.5', '진동'),
        (ReportPage1Layout.yMaxY, '12.3', '진동'),
        (ReportPage1Layout.zMaxY, '12345.7', '진동'),
      ]) {
        final lines = writer.calls
            .where(
              (c) =>
                  c.x == ReportPage1Layout.colDescriptionX &&
                  (c.y - entry.$1).abs() < 40,
            )
            .toList();
        expect(lines.map((c) => c.text).toList(), [
          '최대${entry.$3}이 하부층 정지레벨로부터',
          '${entry.$2}m에서 측정되었습니다.',
        ]);
        for (final line in lines) {
          sizes.add(line.size);
          expect(
            writer.regular.stringMetrics(line.text).advanceWidth * line.size,
            lessThanOrEqualTo(
              ReportPage1Layout.colDescriptionRightX -
                  ReportPage1Layout.colDescriptionX +
                  .001,
            ),
          );
        }
      }
      expect(sizes, hasLength(1));
    });

    test('평균 행 없이 최대값 4개와 속도·거리만 원래 행 높이로 표시한다', () async {
      final result = _siteResult().copyWith(
        noiseMax: 68.9,
        xA95: 1.1,
        xPtp: 12.2,
        yA95: 2.2,
        yPtp: 13.3,
        zA95: 3.3,
        zPtp: 24.4,
        maxSpeed: 1.45,
        distance: 22.6,
      );
      final document = PdfDocument();
      final loaded = await ReportPage1Renderer.load(document);
      final writer = _RecordingTextWriter(loaded.textWriter);
      ReportPage1Renderer(
        document: document,
        background: loaded.background,
        headerLogo: loaded.headerLogo,
        textWriter: writer,
      ).draw(result: result);

      expect(
        writer.calls
            .where((c) => c.x == ReportPage1Layout.colCategoryX)
            .map((c) => c.text)
            .toList(),
        ['소음, 최대', 'X진동 최대', 'Y진동 최대', 'Z진동 최대', '최대 속도', '운행 거리'],
      );
      const expected = [
        '68.9dBA',
        '12.2milli-G',
        '13.3milli-G',
        '24.4milli-G',
        '1.45m/s',
        '22.6m',
      ];
      for (var i = 0; i < expected.length; i++) {
        final y = 999 + i * 108;
        expect(
          writer.calls
              .singleWhere(
                (c) => c.x == ReportPage1Layout.colValueX && c.y == y,
              )
              .text,
          expected[i],
        );
      }
      expect(writer.calls.any((c) => c.text.contains('A95')), isFalse);
    });

    test('제목 띠의 제품 등 여섯 값은 출력하지 않고 기록 정보는 유지한다', () async {
      final result = _siteResult();
      final document = PdfDocument();
      final loaded = await ReportPage1Renderer.load(document);
      final writer = _RecordingTextWriter(loaded.textWriter);
      ReportPage1Renderer(
        document: document,
        background: loaded.background,
        headerLogo: loaded.headerLogo,
        textWriter: writer,
      ).draw(result: result);

      final values = ReportPage1Renderer.headerValues(result);
      final printed = writer.calls.map((c) => c.text).toList();
      for (final key in [
        'product',
        'load',
        'standard',
        'test_type',
        'direction',
        'floors',
      ]) {
        expect(printed, isNot(contains(values[key])));
      }
      for (final key in [
        'measurement_id',
        'engineer_name',
        'datetime',
        'building_name',
      ]) {
        expect(printed, contains(values[key]));
      }
    });

    for (final entry in <String, (double?, double?)>{
      '미측정': (null, null),
      '초록': (5, 12),
      '황색': (15, 22),
      '적색': (22, 31),
      '큰 값': (6754, 6754),
    }.entries) {
      test('Z 최대 설명은 ${entry.key} 결과를 따르고 진동값을 중복하지 않는다', () async {
        final result = _result().copyWith(
          zA95: entry.value.$1,
          zPtp: entry.value.$2,
          zPtpPositionM: 1.5,
        );
        final before = jsonEncode(result.toMap()); // 렌더링 전 데이터 정본
        final document = PdfDocument();
        final loaded = await ReportPage1Renderer.load(document);
        final writer = _RecordingTextWriter(loaded.textWriter);
        ReportPage1Renderer(
          document: document,
          background: loaded.background,
          headerLogo: loaded.headerLogo,
          textWriter: writer,
        ).draw(result: result);

        final metrics = ReportMetrics.from(result);
        final sizes = <num>[];
        for (final (y, metric, fallback) in [
          (ReportPage1Layout.zMaxY, metrics.zMax, '최대 진동 측정 수치'),
        ]) {
          final description = writer.calls
              .where(
                (c) =>
                    c.x == ReportPage1Layout.colDescriptionX &&
                    (c.y - y).abs() < 40,
              )
              .toList();
          expect(
            description.map((c) => c.text).toList(),
            metric.remarkLines ?? [fallback],
          );
          for (final call in description) {
            expect(call.text, isNot(contains('milli-G')));
            expect(call.text, isNot(contains('A95')));
            expect(call.text, isNot(contains('6754')));
            final width =
                writer.regular.stringMetrics(call.text).advanceWidth *
                call.size;
            expect(
              width,
              lessThanOrEqualTo(
                ReportPage1Layout.colDescriptionRightX -
                    ReportPage1Layout.colDescriptionX +
                    .001,
              ),
            );
            sizes.add(call.size);
          }
        }
        expect(sizes.toSet(), hasLength(1));
        expect(writer.calls.any((c) => c.text == 'Z진동 평균'), isFalse);
        expect(writer.calls.any((c) => c.text == metrics.zMax.display), isTrue);
        expect(jsonEncode(result.toMap()), before);
        expect((await document.save()).length, greaterThan(1000));
      });
    }

    test('1쪽 PDF 를 만들어 낸다', () async {
      final bytes = await renderReportPage1(result: _result()); // 만든 PDF

      expect(bytes.length, greaterThan(1000));
      expect(
        String.fromCharCodes(bytes.take(5)),
        '%PDF-',
        reason: 'PDF 머리말이 있어야 한다',
      );

      final file = File(_outputPath); // 대조 스크립트가 읽을 파일
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes);
    });

    test('디버그 모드는 기본으로 꺼져 있다', () async {
      // 표식을 그리면 그만큼 내용이 늘어난다. 기본값으로 부른 결과가 더
      // 작아야 제품 흐름에 표식이 섞이지 않는다는 뜻이다
      final plain = await renderReportPage1(result: _result()); // 기본값
      final marked = await renderReportPage1(
        result: _result(),
        debug: true,
      ); // 표식을 켠 것

      expect(marked.length, greaterThan(plain.length));
    });
  });

  group('ReportPage1Renderer.headerValues — 머리말 문구', () {
    test('하중은 입력 숫자와 단위 표기를 이어 쓰고, 예전 lb 결과는 파운드다', () {
      expect(
        ReportPage1Renderer.headerValues(_siteResult())['load'],
        '2000 킬로그램',
      );
      expect(
        ReportPage1Renderer.headerValues(_siteResult(loadUnit: 'lb'))['load'],
        '2000 파운드',
      );
      final decimal = _siteResult().copyWith(load: 1350.5); // 소수 하중
      expect(ReportPage1Renderer.headerValues(decimal)['load'], '1350.5 킬로그램');
    });

    test('측정 칸은 해석 종류 문구 그대로다', () {
      for (final type in SiteInfo.analysisTypeOptions) {
        expect(
          ReportPage1Renderer.headerValues(
            _siteResult(analysisType: type),
          )['test_type'],
          type,
        );
      }
    });

    test('주소 칸은 예전 결과에 주소 · 우편번호가 있어도 비운다', () {
      // 2026-10-27 사용자 지시 — 주소 · 우편번호를 받지 않고 리포트에도
      // 넣지 않는다. 서식의 주소 제목도 렌더러가 지운다
      expect(ReportPage1Renderer.headerValues(_siteResult())['address'], '');
      final onlyAddress = _result().copyWith(address: '서울시'); // 예전 결과
      expect(ReportPage1Renderer.headerValues(onlyAddress)['address'], '');
    });

    test('제품 칸은 엘리베이터와 기종이고 기종의 쉼표는 공백으로 바꾼다', () {
      expect(
        ReportPage1Renderer.headerValues(_siteResult())['product'],
        '엘리베이터, Gen2',
      );
      expect(
        ReportPage1Renderer.headerValues(
          _siteResult(model: '줄-로우프, 2:1'),
        )['product'],
        '엘리베이터, 줄-로우프 2:1',
      );
    });

    test('층 정보는 Start Floor · Stop Floor 로 적는다', () {
      expect(
        ReportPage1Renderer.headerValues(_siteResult())['floors'],
        'Start Floor : ${_siteResult().bottomFloor}, '
        'Stop Floor : ${_siteResult().topFloor}',
      );
    });

    test('지하층은 B 표기로 적는다', () {
      final basement = _siteResult().copyWith(bottomFloor: -2, topFloor: 5);
      expect(
        ReportPage1Renderer.headerValues(basement)['floors'],
        'Start Floor : B2, Stop Floor : 5',
      );
      final down = basement.copyWith(direction: SiteInfo.directionDown);
      expect(
        ReportPage1Renderer.headerValues(down)['floors'],
        'Start Floor : 5, Stop Floor : B2',
      );
    });

    test('하강이면 최상층에서 출발해 최하층에 선다', () {
      final down = _siteResult().copyWith(
        bottomFloor: 4,
        topFloor: 11,
        direction: SiteInfo.directionDown,
      ); // 하강 결과
      expect(
        ReportPage1Renderer.headerValues(down)['floors'],
        'Start Floor : 11, Stop Floor : 4',
      );
      final legacy = down.copyWith(direction: '상부 → 하부'); // 예전 표기
      expect(
        ReportPage1Renderer.headerValues(legacy)['floors'],
        'Start Floor : 11, Stop Floor : 4',
      );
      final up = down.copyWith(direction: SiteInfo.directionUp); // 상승
      expect(
        ReportPage1Renderer.headerValues(up)['floors'],
        'Start Floor : 4, Stop Floor : 11',
      );
    });

    test('측정 일시는 기기 시간대와 상관없이 한국 시간이다', () {
      final utc = _siteResult().copyWith(
        dateTime: DateTime.utc(2026, 1, 14, 2, 3, 59),
      ); // UTC 02:03:59 = 한국 11:03:59
      expect(
        ReportPage1Renderer.headerValues(utc)['datetime'],
        '14/01/2026 11:03:59 AM',
      );
      final evening = _siteResult().copyWith(
        dateTime: DateTime.utc(2026, 1, 14, 15, 30),
      ); // UTC 15:30 = 한국 다음 날 00:30
      expect(
        ReportPage1Renderer.headerValues(evening)['datetime'],
        '15/01/2026 12:30:00 AM',
      );
    });

    test('엔지니어 칸은 저장된 이름이다', () {
      expect(
        ReportPage1Renderer.headerValues(_siteResult())['engineer_name'],
        '홍길동',
      );
    });

    test('값이 없는 예전 결과는 빈 칸 대신 자리 표시와 기본 문구를 찍는다', () {
      final header = ReportPage1Renderer.headerValues(_result()); // 예전 결과

      expect(header['engineer_name'], ReportPage1Layout.placeholder);
      expect(header['load'], ReportPage1Layout.placeholder);
      expect(header['test_type'], '층간 시험');
      expect(header['product'], '엘리베이터');
      expect(header.values, everyElement(isNot(contains('null'))));
      expect(header['address'], '', reason: '주소 칸만 넣지 않기로 한 칸이다');
      expect(header.values, everyElement(isNot('0')));
    });

    test('긴 주소 · 해석 종류도 PDF 를 만들어 낸다', () async {
      final long =
          _siteResult(
            analysisType: '사이클 저크(가속도증가율) 테스트',
            model: '줄-로우프, 2:1',
          ).copyWith(
            address:
                '경기도 고양시 덕양구 오금동 690 한화 고양 삼송 이지스 '
                '데이터센터 B동 지하 3층 승강기 기계실 옆',
          ); // 가장 긴 문구들
      final bytes = await renderReportPage1(result: long); // 만든 PDF

      expect(bytes.length, greaterThan(1000));
    });

    test('넘칠 수 있는 칸만 폭을 재고 폭은 오른쪽 여백까지다', () {
      expect(
        ReportPage1Layout.maxWidthOf(ReportPage1Layout.address),
        ReportPage1Layout.headerRightLimitX - ReportPage1Layout.address.x,
      );
      expect(
        ReportPage1Layout.maxWidthOf(ReportPage1Layout.testType),
        isNotNull,
      );
      expect(
        ReportPage1Layout.maxWidthOf(ReportPage1Layout.measurementId),
        isNull,
      );
    });
  });
}
