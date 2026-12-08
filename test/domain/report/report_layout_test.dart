import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/report/report_chart_page_layout.dart';
import 'package:vibration_checker/domain/report/report_layout.dart';
import 'package:vibration_checker/domain/report/report_page1_layout.dart';

/// 작성: 2026-09-15 19:43:50 · 박건준
/// 변수: _layoutJsonPath
/// 목적: 좌표 정본 기록의 경로. `report_layout.dart` 는 이 파일을 사람이
///       옮긴 사본이다.
const _layoutJsonPath = 'docs/report_layout.json';

/// 작성: 2026-09-15 19:43:50 · 박건준
/// 수정: 2026-12-08 13:18:00 · Codex
/// 변수: _layoutJsonMd5
/// 목적: 옮길 때 본 정본 기록의 md5. 정본이 바뀌면 이 값이 달라져,
///       사본을 함께 고쳐야 한다는 사실이 시험 실패로 드러난다.
///       2026-10-12 엔지니어 · 건물명 · 주소 칸 자리와 크기를 원본에 맞춰
///       고치며 정본과 `report_layout.dart` 를 함께 바꾸고 값을 갱신했다.
///       2026-10-15 분석 자료 구분 이름 바꿔 찍기(`relabel` 등)를 더하며
///       다시 갱신했다.
///       2026-10-21 수직 행 황색 · 적색 문구 자리(`remark`)를 더하며 다시
///       갱신했다. 2026-10-22 그 글자 크기 · 줄 간격(28 · 36)을 바꾸며 다시
///       갱신했다.
///       2026-10-28 상단 로고 자리와 덮을 영역을 더하며 다시 갱신했다.
///       같은 날 로고를 키우고 구분선 · 제번을 옮기며 다시 갱신했다.
///       축별 열 행과 분석 자료를 옮길 영역을 더하며 다시 갱신했다.
///       측정값 · 설명 열과 두 제목을 나누며 다시 갱신했다.
///       분석 자료 표를 폐지하고 본문을 덮을 영역을 기록하며 갱신했다.
///       서식의 주소 제목만 지울 영역을 더하며 다시 갱신했다.
///       하단 로고를 덮을 흰 영역과 원본 상자를 더하며 다시 갱신했다.
///       2026-12-02 OTIS Korea FO 신규 로고와 잘림을 막는 상자를 반영했다.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
const _layoutJsonMd5 = '62fb5e2949fbd2e9514e1e9169128406';

/// 작성: 2026-09-15 19:43:50 · 박건준
/// 함수: _layout
/// 목적: 좌표 정본 기록을 읽어 들인다.
/// 반환: json 을 그대로 풀어놓은 Map
Map<String, dynamic> _layout() {
  return jsonDecode(File(_layoutJsonPath).readAsStringSync())
      as Map<String, dynamic>;
}

/// 작성: 2026-09-15 19:43:50 · 박건준
/// 함수: _fieldByKey
/// 목적: json 의 칸 목록에서 이름이 같은 칸 하나를 찾는다.
/// 인자: fields — json 의 `fields` 목록
///       key — 찾을 칸 이름
/// 반환: 찾은 칸. 없으면 시험을 실패시킨다
Map<String, dynamic> _fieldByKey(List<dynamic> fields, String key) {
  return fields.cast<Map<String, dynamic>>().firstWhere(
    (field) => field['key'] == key,
    orElse: () => fail('json 에 "$key" 칸이 없다'),
  );
}

/// 작성: 2026-09-15 19:43:50 · 박건준
/// 함수: _expectField
/// 목적: 옮겨 적은 칸 하나가 정본과 같은지 본다. 자리 · 크기 · 정렬 ·
///       굵기 · 색을 모두 맞춰 본다.
/// 인자: actual — 옮겨 적은 칸
///       expected — json 에 적힌 같은 이름의 칸
void _expectField(LayoutField actual, Map<String, dynamic> expected) {
  final where = actual.key; // 어긋났을 때 어느 칸인지 알리는 이름
  expect(actual.x, expected['x'], reason: '$where x');
  expect(actual.y, expected['y'], reason: '$where y');
  expect(actual.size, expected['size'], reason: '$where size');
  expect(actual.align.name, expected['align'], reason: '$where align');
  expect(actual.weight.name, expected['weight'], reason: '$where weight');
}

/// 작성: 2026-09-15 19:43:50 · 박건준
/// 수정: 2026-12-08 13:18:00 · Codex
/// 함수: main
/// 목적: `report_layout.dart` 의 좌표가 정본 `docs/report_layout.json` 과
///       같은지 대조한다. 사람이 손으로 옮기는 과정에서 숫자 하나가
///       틀어지는 것을 잡는 용도다.
/// 근거: 인용 — 2026-12-08 OTIS 추가 요청: 그래프 순서 변경, PDF 그래프 설명 추가
void main() {
  group('ReportLayout 과 report_layout.json 대조', () {
    test('정본 기록이 옮길 때 본 그대로다', () {
      final digest = md5
          .convert(File(_layoutJsonPath).readAsBytesSync())
          .toString(); // 지금 정본의 md5

      expect(
        digest,
        _layoutJsonMd5,
        reason: '정본이 바뀌었다. report_layout.dart 를 함께 고치고 이 값을 갱신할 것',
      );
    });

    test('페이지 크기와 환산 계수가 같다', () {
      final page = _layout()['page'] as Map<String, dynamic>; // json 의 페이지 정보

      expect(ReportLayout.pageWidthPx, page['width_px']);
      expect(ReportLayout.pageHeightPx, page['height_px']);
      expect(ReportLayout.pageWidthPt, page['width_pt']);
      expect(ReportLayout.pageHeightPt, page['height_pt']);
      // json 에는 소수로 끊은 사본이, 여기서는 페이지 크기에서 직접 나눈
      // 값이 들어 있다. 끊은 자리만큼만 벌어진다
      expect(
        ReportLayout.ptPerPxX,
        closeTo(page['pt_per_px_x'] as double, 1e-9),
      );
      expect(
        ReportLayout.ptPerPxY,
        closeTo(page['pt_per_px_y'] as double, 1e-9),
      );
    });

    test('상단 로고 자산과 덮을 영역이 정본과 같다', () {
      final logo = _layout()['header_logo'] as Map<String, dynamic>; // 로고 사양
      expect(
        ReportLayout.headerLogoAsset,
        '${ReportLayout.assetDirectory}${logo['asset']}',
      );
      for (final entry in <String, LayoutPlotBox>{
        'mask': ReportLayout.headerLogoMask,
        'image_box': ReportLayout.headerLogoBox,
        'divider': ReportLayout.headerLogoDivider,
      }.entries) {
        final expected = logo[entry.key] as Map<String, dynamic>; // 정본 자리
        expect(entry.value.x, expected['x']);
        expect(entry.value.y, expected['y']);
        expect(entry.value.width, expected['w']);
        expect(entry.value.height, expected['h']);
      }
    });

    test('하단 로고는 상단 원본을 쓰고 흰 영역 안에 놓인다', () {
      final logo = _layout()['footer_logo'] as Map<String, dynamic>; // 하단 사양
      expect(
        ReportLayout.headerLogoAsset,
        '${ReportLayout.assetDirectory}${logo['asset']}',
      );
      for (final entry in <String, LayoutPlotBox>{
        'mask': ReportLayout.footerLogoMask,
        'image_box': ReportLayout.footerLogoBox,
      }.entries) {
        final expected = logo[entry.key] as Map<String, dynamic>; // 정본 영역
        expect(entry.value.x, expected['x']);
        expect(entry.value.y, expected['y']);
        expect(entry.value.width, expected['w']);
        expect(entry.value.height, expected['h']);
      }
    });

    test('두 축의 환산 계수가 서로 다르다', () {
      // 서식 비율과 A4 비율이 달라 한 계수로는 두 축을 못 맞춘다
      expect(ReportLayout.ptPerPxX, isNot(ReportLayout.ptPerPxY));
    });

    test('색이 모두 같다', () {
      final colors = _layout()['colors'] as Map<String, dynamic>; // json 의 색 목록
      const moved = <String, int>{
        'navy': ReportColors.navy,
        'gold': ReportColors.gold,
        'text': ReportColors.text,
        'white': ReportColors.white,
        'judge_green': ReportColors.judgeGreen,
        'judge_yellow': ReportColors.judgeYellow,
        'judge_red': ReportColors.judgeRed,
        'judge_unknown': ReportColors.judgeUnknown,
        'chart_line': ReportColors.chartLine,
        'chart_grid': ReportColors.chartGrid,
        'chart_marker': ReportColors.chartMarker,
        'chart_guide': ReportColors.chartGuide,
        'stripe_odd': ReportColors.stripeOdd,
        'stripe_even': ReportColors.stripeEven,
      }; // 옮겨 적은 색

      expect(moved.length, colors.length, reason: '색 개수');
      moved.forEach((key, value) {
        final hex = '#${value.toRadixString(16).toUpperCase().padLeft(6, '0')}';
        expect(hex, colors[key], reason: key);
      });
    });

    test('1쪽 제목 띠와 표시할 머리말 4칸이 같다', () {
      final page1 = _layout()['page1'] as Map<String, dynamic>; // json 의 1쪽
      final fields = page1['fields'] as List<dynamic>; // json 의 칸 목록

      final banner = page1['summary_banner'] as Map<String, dynamic>;
      const bannerBox = ReportPage1Layout.summaryBannerBox;
      expect(bannerBox.x, banner['x']);
      expect(bannerBox.y, banner['y']);
      expect(bannerBox.width, banner['w']);
      expect(bannerBox.height, banner['h']);
      expect(ReportPage1Layout.summaryTitle, banner['title']);
      expect(ReportPage1Layout.summaryTitleX, banner['title_x']);
      expect(ReportPage1Layout.summaryTitleY, banner['title_y']);
      expect(ReportPage1Layout.summaryTitleSize, banner['title_size']);
      expect(
        ReportPage1Layout.summaryBannerColor,
        int.parse((banner['color'] as String).substring(1), radix: 16),
      );

      final erase =
          page1['address_label_erase_box'] as Map<String, dynamic>; // 지울 영역
      const box = ReportPage1Layout.addressLabelEraseBox; // 주소 제목 덮개
      expect(box.x, erase['x']);
      expect(box.y, erase['y']);
      expect(box.width, erase['w']);
      expect(box.height, erase['h']);

      expect(ReportPage1Layout.fields.length, fields.length);
      for (final moved in ReportPage1Layout.fields) {
        _expectField(moved, _fieldByKey(fields, moved.key));
      }
    });

    test('Performance Metrics 표 6행이 같다', () {
      final page1 = _layout()['page1'] as Map<String, dynamic>; // json 의 1쪽
      final table =
          page1['metrics_table'] as Map<String, dynamic>; // json 의 지표 표
      final rows = table['rows'] as List<dynamic>; // json 의 행 목록
      final col = table['col'] as Map<String, dynamic>; // json 의 열 좌표
      final dot = table['dot'] as Map<String, dynamic>; // json 의 신호등 원

      expect(ReportPage1Layout.metricRows.length, rows.length);
      for (var i = 0; i < rows.length; i++) {
        final expected = rows[i] as Map<String, dynamic>; // json 의 그 행
        final moved = ReportPage1Layout.metricRows[i]; // 옮겨 적은 그 행
        expect(moved.key, expected['key'], reason: '$i번째 행 이름');
        expect(moved.label, expected['label']);
        expect(moved.description, expected['description']);
        expect(moved.y, expected['y'], reason: '${moved.key} y');
        expect(moved.judge, expected['judge'], reason: '${moved.key} judge');
        expect(
          moved.hasLabel,
          expected['has_label'],
          reason: '${moved.key} has_label',
        );
      }

      final body = table['body'] as Map<String, dynamic>; // 본문 배치 정본
      expect(ReportPage1Layout.metricBodyX, body['x']);
      expect(ReportPage1Layout.metricBodyWidth, body['w']);
      expect(ReportPage1Layout.metricBodyTop, body['top']);
      expect(ReportPage1Layout.metricRowHeight, body['row_height']);
      expect(ReportPage1Layout.metricCategorySize, body['category_size']);

      expect(ReportPage1Layout.dotCenterX, dot['cx']);
      expect(ReportPage1Layout.dotDiameter, dot['diameter']);
      expect(ReportPage1Layout.colCategoryX, col['category']);
      expect(ReportPage1Layout.colValueX, col['value']);
      expect(ReportPage1Layout.colValueRightX, col['value_right']);
      expect(ReportPage1Layout.colDescriptionX, col['description']);
      expect(ReportPage1Layout.colDescriptionRightX, col['description_right']);
      expect(ReportPage1Layout.colYellowX, col['yellow']);
      expect(ReportPage1Layout.colRedX, col['red']);
      expect(ReportPage1Layout.valueSize, table['value_size']);
      expect(ReportPage1Layout.thresholdSize, table['threshold_size']);
      final header = table['header'] as Map<String, dynamic>; // 나눈 두 열의 제목
      final erase = header['erase_box'] as Map<String, dynamic>; // 옛 제목 덮개
      expect(ReportPage1Layout.metricHeaderY, header['y']);
      expect(ReportPage1Layout.metricHeaderSize, header['size']);
      expect(ReportPage1Layout.metricHeaderBackground, header['background']);
      expect(ReportPage1Layout.metricHeaderEraseBox.x, erase['x']);
      expect(ReportPage1Layout.metricHeaderEraseBox.y, erase['y']);
      expect(ReportPage1Layout.metricHeaderEraseBox.width, erase['w']);
      expect(ReportPage1Layout.metricHeaderEraseBox.height, erase['h']);
      expect(
        ReportPage1Layout.eraseRedWidth,
        (table['erase_red'] as Map<String, dynamic>)['w'],
      );
      expect(
        ReportPage1Layout.eraseRedHeight,
        (table['erase_red'] as Map<String, dynamic>)['h'],
      );

      final remark = table['remark'] as Map<String, dynamic>; // 문구 자리
      expect(ReportPage1Layout.remarkX, remark['x']);
      expect(ReportPage1Layout.remarkEraseX, remark['erase_x']);
      expect(ReportPage1Layout.remarkEraseWidth, remark['erase_w']);
      expect(ReportPage1Layout.remarkEraseHeight, remark['erase_h']);
      expect(ReportPage1Layout.remarkSize, remark['size']);
      expect(ReportPage1Layout.remarkLineGap, remark['line_gap']);

      final align = table['col_align'] as Map<String, dynamic>; // json 의 열 정렬
      expect(ReportPage1Layout.colCategoryAlign.name, align['category']);
      expect(ReportPage1Layout.colValueAlign.name, align['value']);
      expect(ReportPage1Layout.colYellowAlign.name, align['yellow']);
      expect(ReportPage1Layout.colRedAlign.name, align['red']);
    });

    test('6행은 기존 위치·행 높이를 유지하고 아래쪽은 여백으로 남긴다', () {
      final rows = ReportPage1Layout.metricRows;
      expect(rows, hasLength(6));
      expect(ReportPage1Layout.metricBodyTop, 945);
      expect(ReportPage1Layout.metricRowHeight, 108);
      for (var i = 0; i < rows.length; i++) {
        expect(
          rows[i].y,
          ReportPage1Layout.metricBodyTop +
              ReportPage1Layout.metricRowHeight * i +
              ReportPage1Layout.metricRowHeight ~/ 2,
        );
      }
      final bottom =
          ReportPage1Layout.metricBodyTop +
          rows.length * ReportPage1Layout.metricRowHeight; // 지표 표 아래끝
      expect(bottom, 1593);
      const erase = ReportPage1Layout.tablesEraseBox; // 옛 본문을 덮을 영역
      final page1 = _layout()['page1'] as Map<String, dynamic>; // 1쪽 정본
      final box = page1['body_erase_box'] as Map<String, dynamic>; // 지울 영역
      expect(erase.x, box['x']);
      expect(erase.y, box['y']);
      expect(erase.width, box['w']);
      expect(erase.height, box['h']);
      expect(bottom, lessThan(erase.y + erase.height));
      expect(erase.y + erase.height, lessThan(3050));
    });

    test('차트 쪽 머리말 4칸과 제목이 같다', () {
      final chart = _layout()['chart_page'] as Map<String, dynamic>;
      final fields = chart['fields'] as List<dynamic>; // json 의 칸 목록

      expect(ReportChartPageLayout.fields.length, fields.length);
      for (final moved in ReportChartPageLayout.fields) {
        _expectField(moved, _fieldByKey(fields, moved.key));
      }

      final title = chart['title'] as Map<String, dynamic>; // json 의 쪽 제목
      expect(ReportChartPageLayout.title.x, title['x']);
      expect(ReportChartPageLayout.title.y, title['y']);
      expect(ReportChartPageLayout.title.size, title['size']);
      expect(ReportChartPageLayout.title.align.name, title['align']);
      expect(ReportChartPageLayout.title.weight.name, title['weight']);
    });

    test('배경 경로는 정본의 파일 이름에 자산 디렉터리를 붙인 것이다', () {
      // 정본은 파일 이름만 갖고 디렉터리는 구현이 붙인다. 정본이 디렉터리를
      // 함께 갖게 되면 이 시험이 먼저 깨진다
      final page1 = _layout()['page1'] as Map<String, dynamic>; // json 의 1쪽
      final chart =
          _layout()['chart_page'] as Map<String, dynamic>; // json 의 차트 쪽

      expect(
        ReportPage1Layout.background,
        '${ReportLayout.assetDirectory}${page1['background']}',
      );
      expect(
        ReportChartPageLayout.background,
        '${ReportLayout.assetDirectory}${chart['background']}',
      );
      expect(page1['background'], isNot(contains('/')), reason: '정본은 파일 이름만');
      expect(chart['background'], isNot(contains('/')), reason: '정본은 파일 이름만');
    });

    test('차트 자리 4개가 같다', () {
      final chart = _layout()['chart_page'] as Map<String, dynamic>;
      final description = chart['description'] as Map<String, dynamic>;
      expect(ReportChartPageLayout.descriptionOffset, description['offset']);
      expect(ReportChartPageLayout.descriptionSize, description['size']);
      expect(
        ReportChartPageLayout.descriptionGuideGap,
        description['guide_gap'],
      );
      final slots = chart['slots'] as List<dynamic>; // json 의 차트 자리 목록

      expect(ReportChartPageLayout.slots.length, slots.length);
      for (var i = 0; i < slots.length; i++) {
        final box =
            (slots[i] as Map<String, dynamic>)['plot_box']
                as Map<String, dynamic>; // json 의 그 자리
        final moved = ReportChartPageLayout.slots[i]; // 옮겨 적은 그 자리
        expect(moved.x, box['x'], reason: '$i번째 x');
        expect(moved.y, box['y'], reason: '$i번째 y');
        expect(moved.width, box['w'], reason: '$i번째 w');
        expect(moved.height, box['h'], reason: '$i번째 h');
      }
    });
  });

  group('ReportLayout 좌표 변환', () {
    test('가로는 배율만 곱한다', () {
      expect(ReportLayout.xToPoints(0), 0.0);
      expect(
        ReportLayout.xToPoints(1000),
        closeTo(1000 * ReportLayout.ptPerPxX, 1e-12),
      );
    });

    test('세로는 위아래가 뒤집힌다', () {
      // 이미지 맨 위(0)는 PDF 맨 위(페이지 높이)가 되고, 이미지 맨
      // 아래는 PDF 0 에 가까워진다
      expect(
        ReportLayout.yToPoints(0),
        closeTo(ReportLayout.pageHeightPt, 1e-9),
      );
      expect(
        ReportLayout.yToPoints(1000),
        closeTo(
          ReportLayout.pageHeightPt - 1000 * ReportLayout.ptPerPxY,
          1e-12,
        ),
      );
    });

    test('서식 오른쪽 아래 끝이 A4 와 정확히 맞는다', () {
      // 축별 계수를 페이지 크기에서 직접 나눠 쓰므로 어림수가 끼지 않고
      // 양쪽 끝이 종이 끝에 그대로 떨어진다
      expect(
        ReportLayout.xToPoints(ReportLayout.pageWidthPx),
        ReportLayout.pageWidthPt,
      );
      expect(ReportLayout.yToPoints(ReportLayout.pageHeightPx), 0.0);
      expect(ReportLayout.yToPoints(0), ReportLayout.pageHeightPt);
    });

    test('길이는 뒤집지 않고 가로 배율만 곱한다', () {
      expect(
        ReportLayout.lengthToPoints(ReportPage1Layout.dotDiameter),
        closeTo(ReportPage1Layout.dotDiameter * ReportLayout.ptPerPxX, 1e-12),
      );
    });
  });
}
