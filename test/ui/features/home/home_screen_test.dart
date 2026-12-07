import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration_checker/adapter/storage/prefs_store.dart';
import 'package:vibration_checker/domain/session/measurement_session.dart';
import 'package:vibration_checker/ui/features/home/home_screen.dart';

/// 작성: 2026-10-11 17:28:28 · 박건준
/// 변수: _startScreenText
/// 목적: 측정 시작이 통과했을 때 넘어가는 자리에 띄우는 문구. 시작 화면
///       대신 이 문구가 보이면 홈 화면이 `/start` 로 넘어간 것이다.
const String _startScreenText = '시작 화면 자리';

/// 작성: 2026-10-11 17:28:28 · 박건준
/// 함수: _pumpHome
/// 목적: 홈 화면을 길쭉한 화면에 띄운다. 입력칸이 모두 한 화면에 들어오게
///       해 스크롤 없이 누를 수 있게 하고, `/start` 로 넘어가는지 볼 수
///       있게 라우터를 단다.
/// 인자: tester — 위젯 시험 도구
Future<void> _pumpHome(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp.router(
      routerConfig: GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
          GoRoute(
            path: '/start',
            builder: (_, _) => const Scaffold(body: Text(_startScreenText)),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 작성: 2026-10-11 17:28:28 · 박건준
/// 수정: 2026-12-03 16:00:47 · Codex
/// 함수: _field
/// 목적: 홈의 다섯 입력칸을 위에서부터 찾는다.
///       제번(0) · 현장명(1) · 최하층(2) · 최상층(3) · 참고사항(4) 순서다.
/// 인자: index — 입력칸의 순서
/// 반환: 해당 텍스트 입력칸을 찾는 조건
Finder _field(int index) => find.byType(TextField).at(index);

/// 작성: 2026-10-11 17:28:28 · 박건준
/// 수정: 2026-12-03 16:00:47 · Codex
/// 함수: _fillRequired
/// 목적: 필수 입력칸을 검사를 통과하는 값으로 모두 채운다. 참고사항은
///       비워 둔다.
/// 인자: tester — 위젯 시험 도구
Future<void> _fillRequired(WidgetTester tester) async {
  await tester.enterText(_field(0), 'J-1');
  await tester.enterText(_field(1), '현장');
  await tester.enterText(_field(2), '1');
  await tester.enterText(_field(3), '8');
  await tester.pumpAndSettle();
}

/// 작성: 2026-10-04 14:35:59 · 박건준
/// 수정: 2026-12-03 16:00:47 · Codex
/// 함수: main
/// 목적: 삭제한 항목 없이 남은 필수 입력만으로 측정을 시작하는지 검사한다.
///       과거 방향 · 기종 · 하중 · 해석 종류는 새 측정에 재사용하지 않는지,
///       제번 · 현장명 · B층 입력 검사와 즉시 저장, 참고사항의 일회성을 확인한다.
void main() {
  setUp(() => MeasurementSession.instance.currentSite = null);

  testWidgets('기존 저장값 중 남은 현장 정보만 복원하고 삭제한 항목은 새 측정에 싣지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({
      'lastSite': jsonEncode({
        'jobNo': 'J-OLD',
        'siteName': '현장',
        'bottomFloor': 'B1',
        'topFloor': '8',
        'direction': '하강',
        'model': 'Gen2',
        'load': '4400',
        'loadUnit': 'lb',
        'analysisType': '브레이크 기능',
      }),
    });
    await _pumpHome(tester);
    expect(find.text('J-OLD'), findsOneWidget);
    expect(find.text('B1'), findsOneWidget);
    for (final label in [
      '운전 방향',
      '상승',
      '하강',
      '기종',
      '하중',
      'kg',
      '분석 내용',
      '해석 종류',
      '4400',
      'Gen2',
    ]) {
      expect(find.text(label), findsNothing, reason: label);
    }
    await tester.tap(find.text('측정 시작'));
    await tester.pumpAndSettle();
    expect(find.text(_startScreenText), findsOneWidget);
    final site = MeasurementSession.instance.currentSite!;
    expect(site.direction, '');
    expect(site.model, '');
    expect(site.load, '');
    expect(site.analysisType, '');
    final saved = await PrefsStore.instance.loadLastSite();
    for (final key in ['direction', 'model', 'load', 'analysisType']) {
      expect(saved[key], '', reason: key);
    }
  });

  testWidgets('남은 입력은 측정을 시작하지 않아도 바로 저장된다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pumpHome(tester);
    await tester.enterText(_field(0), 'J-77');
    await tester.enterText(_field(1), '새 현장');
    await tester.pumpAndSettle();
    final saved = await PrefsStore.instance.loadLastSite();
    expect(saved['jobNo'], 'J-77');
    expect(saved['siteName'], '새 현장');
  });

  testWidgets('예시 힌트 없이 층수 · 하중 힌트만 두고 지하층 안내를 단다', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await _pumpHome(tester);

    expect(find.textContaining('예:'), findsNothing);
    expect(find.text('도로명 주소'), findsNothing);
    expect(find.text('지하층은 B1, B2 처럼 입력합니다'), findsOneWidget);
  });

  testWidgets('현장 정보와 측정 구간 다음에 참고사항을 배치한다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pumpHome(tester);
    expect(find.byType(TextField), findsNWidgets(5));
    expect(find.byType(SegmentedButton<String>), findsNothing);
    expect(
      tester.getTopLeft(find.text('최하층')).dy,
      lessThan(tester.getTopLeft(find.text('추가 참고사항 (선택)')).dy),
    );
    expect(find.text('메일 본문에 들어갑니다'), findsOneWidget);
  });

  testWidgets('제번과 현장명이 비어 있으면 시작하지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pumpHome(tester);
    await tester.tap(find.text('측정 시작'));
    await tester.pumpAndSettle();
    expect(find.text(_startScreenText), findsNothing);
    expect(MeasurementSession.instance.currentSite, isNull);
  });

  testWidgets('잘못된 층 표기는 계속 검사한다', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await _pumpHome(tester);
    await _fillRequired(tester);
    await tester.enterText(_field(2), 'B');
    await tester.tap(find.text('측정 시작'));
    await tester.pumpAndSettle();

    expect(find.text(_startScreenText), findsNothing);
    expect(
      find.text('층수는 1 이상 숫자로,\n지하층은 B1 처럼 입력하세요'),
      findsOneWidget,
      reason: '쉼표에서 줄을 바꾼다',
    );
  });

  testWidgets('지하층은 소문자로 넣어도 B 로 바뀌어 측정에 실린다', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await _pumpHome(tester);
    await _fillRequired(tester);
    await tester.enterText(_field(2), 'b2');
    await tester.pumpAndSettle();
    expect(find.text('B2'), findsOneWidget);
    await tester.tap(find.text('측정 시작'));
    await tester.pumpAndSettle();

    expect(find.text(_startScreenText), findsOneWidget);
    expect(MeasurementSession.instance.currentSite!.bottomFloor, 'B2');
  });

  testWidgets('참고사항만 비어 있으면 측정을 시작한다', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await _pumpHome(tester);
    await _fillRequired(tester);
    await tester.tap(find.text('측정 시작'));
    await tester.pumpAndSettle();

    expect(find.text(_startScreenText), findsOneWidget);
    final site = MeasurementSession.instance.currentSite!; // 실린 현장 정보
    expect(site.load, '');
    expect(site.direction, '');
    expect(site.model, '');
    expect(site.analysisType, '');
    expect(site.notes, '');
  });

  testWidgets('참고사항은 측정에 실리지만 기기에는 저장하지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await _pumpHome(tester);
    await _fillRequired(tester);
    await tester.enterText(_field(4), '도어 쪽 소음 큼');
    await tester.tap(find.text('측정 시작'));
    await tester.pumpAndSettle();

    expect(MeasurementSession.instance.currentSite!.notes, '도어 쪽 소음 큼');
    final saved = await PrefsStore.instance.loadLastSite(); // 저장된 현장 정보
    expect(saved.containsKey('notes'), isFalse);
    expect(saved['jobNo'], 'J-1');
  });
}
