import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vibration_checker/domain/session/measurement_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:vibration_checker/adapter/storage/measurement_repository.dart';
import 'package:vibration_checker/adapter/storage/storage_file_access.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/ui/features/result/result_charts_screen.dart';
import 'package:vibration_checker/ui/features/result/result_screen.dart';

/// 작성: 2026-10-04 18:15:24 · 박건준
/// 클래스: _TempPathProvider
/// 목적: 저장소의 기준 폴더를 시험마다 새로 만든 임시 폴더로 바꿔 끼운다.
class _TempPathProvider extends PathProviderPlatform {
  /// 임시 폴더 경로
  final String root;

  /// 작성: 2026-10-04 18:15:24 · 박건준
  /// 함수: _TempPathProvider
  /// 목적: 돌려줄 임시 폴더 경로를 받는다.
  /// 인자: root — 임시 폴더 경로
  _TempPathProvider(this.root);

  /// 작성: 2026-10-04 18:15:24 · 박건준
  /// 함수: getExternalStoragePath
  /// 목적: 외부 저장소 자리 대신 임시 폴더를 돌려준다.
  @override
  Future<String?> getExternalStoragePath() async => root;

  /// 작성: 2026-10-04 18:15:24 · 박건준
  /// 함수: getApplicationDocumentsPath
  /// 목적: 앱 문서 폴더 자리 대신 임시 폴더를 돌려준다.
  @override
  Future<String?> getApplicationDocumentsPath() async => root;
}

/// 작성: 2026-10-04 18:15:24 · 박건준
/// 수정: 2026-12-03 16:00:47 · Codex
/// 함수: _result
/// 목적: 기존 입력 형식의 측정 결과를 만들어 새 UI와의 호환을 검사한다.
///       주소 · 우편번호 · 하중은 현재 필수가 아닌 과거 저장값이다.
/// 인자: id — 측정 ID
///       measuredAt — 측정 시각
///       zPtp — Z축 진동 P2P (mg)
///       legacy — true 면 하중 · 우편번호를 받기 전의 예전 결과
/// 반환: 측정 결과
MeasurementResult _result(
  String id,
  DateTime measuredAt,
  double zPtp, {
  bool legacy = false,
}) {
  return MeasurementResult(
    id: id,
    jobNo: 'J-1',
    siteName: '현장',
    address: '서울시',
    bottomFloor: 1,
    topFloor: 8,
    direction: '상승',
    model: 'Gen2',
    load: legacy ? null : 2000.0,
    loadUnit: legacy ? null : 'kg',
    postalCode: legacy ? null : '06236',
    dateTime: measuredAt,
    xPtp: 26.0,
    yPtp: 5.0,
    zPtp: zPtp,
    noiseMax: 45.0,
    distance: 57.1,
    maxSpeed: 1.74,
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

/// 작성: 2026-10-04 18:15:24 · 박건준
/// 함수: _settle
/// 목적: 파일 읽기처럼 시험 시계 밖에서 도는 작업이 끝날 틈을 준 뒤 화면을
///       다시 그린다.
/// 인자: tester — 위젯 시험 도구
Future<void> _settle(WidgetTester tester) async {
  for (var round = 0; round < 40; round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pump(const Duration(seconds: 1)); // 시트가 올라오는 움직임
}

/// 작성: 2026-10-04 18:15:24 · 박건준
/// 수정: 2026-12-08 16:31:14 · Codex
/// 함수: main
/// 목적: 최대 중심 여섯 지표 · 평균 숨김 · 결과 비교 · 그래프 이동을 검사한다.
///       신규 기록은 중립 측정 구간으로, 기존 방향 기록은 출발 → 도착으로 표시한다.
///       재실행은 방향을 묻거나 과거 하중을 요구하지 않고 남은 현장 정보로 시작한다.
///       접두어 없는 신규 이름과 기존 기록의 이름을 함께 검사한다.
/// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
///       인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
///       최종 시험의 임시 폴더 정리에서 Windows 공유 잠금 32가 재현되어
///       기존 제한 재시도만 사용한다. 화면 검증과 제품 코드는 바꾸지 않는다.
void main() {
  late Directory temp; // 이번 시험이 쓸 임시 폴더

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('otis_result_screen');
    PathProviderPlatform.instance = _TempPathProvider(temp.path);
  });

  tearDown(() async {
    if (await temp.exists()) {
      await StorageFileAccess.retry(() => temp.delete(recursive: true));
    }
  });

  testWidgets('평균은 숨기고 최대와 소음 · 거리 · 속도 여섯 줄만 경고와 함께 표시', (tester) async {
    await tester.runAsync(
      () => MeasurementRepository.instance.save(
        _result(
          '20260114-110359',
          DateTime(2026, 1, 14, 11, 3, 59),
          31.0,
        ).copyWith(xA95: 14.0, yA95: 5.0, zA95: 22.0),
      ),
    );

    await tester.pumpWidget(
      const MaterialApp(home: ResultScreen(id: '20260114-110359')),
    );
    await _settle(tester);

    for (final label in <String>[
      'X축 진동 최대 [mg]',
      'Y축 진동 최대 [mg]',
      'Z축 진동 최대 [mg]',
      '소음 최대 [dBA]',
      '운행 거리 [m]',
      '최대 속도 [m/s]',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.textContaining('Peak to Peak'), findsNothing);
    expect(find.textContaining('수직'), findsNothing);
    expect(find.textContaining('수평'), findsNothing);
    expect(find.text('26.0'), findsOneWidget);
    expect(find.text('1.74'), findsOneWidget, reason: '리포트와 같은 둘째 자리');
    expect(
      find.byIcon(Icons.error_outline),
      findsNWidgets(2),
      reason: '화면의 X 최대 · Z 최대만 초과 표시, 저장된 A95 초과는 숨긴다',
    );
    expect(
      find.text('13.5mg 초과 시 적색'),
      findsNothing,
      reason: '평균 기준 안내도 표시하지 않는다',
    );
    expect(find.text('21mg 초과 시 적색'), findsNothing);
    expect(find.textContaining('진동 평균'), findsNothing);
    expect(
      find.text('25.5mg 초과 시 적색'),
      findsNWidgets(2),
      reason: '기준을 반올림해 26 으로 보이지 않는다',
    );
    expect(find.text('30mg 초과 시 적색'), findsOneWidget);
    expect(find.text('테스트 재실행'), findsOneWidget);
    expect(find.text('그래프 보기'), findsOneWidget);
    expect(find.text('측정 그래프'), findsNothing, reason: '그래프는 따로 연다');
  });

  testWidgets('그래프 보기를 누르면 그래프 화면이 열린다', (tester) async {
    await tester.runAsync(
      () => MeasurementRepository.instance.save(
        _result('20260114-110359', DateTime(2026, 1, 14, 11, 3, 59), 8.0),
      ),
    );
    final router = GoRouter(
      initialLocation: '/result/20260114-110359',
      routes: [
        GoRoute(
          path: '/result/:id',
          builder: (_, s) => ResultScreen(id: s.pathParameters['id']!),
        ),
        GoRoute(
          path: '/result/:id/charts',
          builder: (_, s) => ResultChartsScreen(id: s.pathParameters['id']!),
        ),
      ],
    ); // 결과 · 그래프 두 경로
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await _settle(tester);
    await tester.ensureVisible(find.text('그래프 보기'));
    await tester.tap(find.text('그래프 보기'));
    await _settle(tester);

    expect(find.text('측정 그래프'), findsOneWidget);
    expect(find.text('up_J-1 · 현장'), findsOneWidget);
    expect(find.text('X축 진동 [milli-G]'), findsOneWidget);
  });

  testWidgets('머리 카드 층은 출발 → 도착이라 하강이면 최상층부터다', (tester) async {
    await tester.runAsync(() async {
      await MeasurementRepository.instance.save(
        _result(
          '20260114-110359',
          DateTime(2026, 1, 14, 11, 3, 59),
          8.0,
        ).copyWith(direction: '하강'),
      );
      await MeasurementRepository.instance.save(
        _result('20260113-090000', DateTime(2026, 1, 13, 9), 8.0),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(home: ResultScreen(id: '20260114-110359')),
    );
    await _settle(tester);
    expect(find.text('하강 · 8층 → 1층 · Gen2'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      const MaterialApp(home: ResultScreen(id: '20260113-090000')),
    );
    await _settle(tester);
    expect(find.text('상승 · 1층 → 8층 · Gen2'), findsOneWidget);
  });

  testWidgets('거치 · 미보정 기종 경고는 띄우지 않는다 (2026-10-27)', (tester) async {
    for (final (minute, placement) in <(int, String?)>[
      (1, 'faceUp'),
      (2, 'tilted'),
      (3, null),
    ]) {
      final id = '20260114-11${minute.toString().padLeft(2, '0')}00';
      await tester.runAsync(
        () => MeasurementRepository.instance.save(
          _result(id, DateTime(2026, 1, 14, 11, minute), 8.0).copyWith(
            placement: placement,
            placementGravityZMg: 0.0,
            deviceModel: 'SM-A536N',
            deviceCompensation: 'none',
          ),
        ),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(home: ResultScreen(id: id)));
      await _settle(tester);
      expect(find.textContaining('거치로 측정됨'), findsNothing, reason: placement);
      expect(find.textContaining('미보정 기종'), findsNothing, reason: placement);
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
      expect(find.text('테스트 재실행'), findsOneWidget);
    }
  });

  testWidgets('다른 저장 결과를 골라 비교 값과 차이를 보여준다', (tester) async {
    await tester.runAsync(() async {
      await MeasurementRepository.instance.save(
        _result('20260114-110359', DateTime(2026, 1, 14, 11, 3, 59), 20.0),
      );
      await MeasurementRepository.instance.save(
        _result('20260113-090000', DateTime(2026, 1, 13, 9), 8.0),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(home: ResultScreen(id: '20260114-110359')),
    );
    await _settle(tester);
    await tester.tap(find.text('결과 비교'));
    await _settle(tester);
    await tester.tap(find.text('2026-01-13 09:00'));
    await tester.pumpAndSettle();

    expect(find.text('비교 8.0'), findsOneWidget);
    expect(find.text('차이 +12.0'), findsOneWidget, reason: 'Z: 20.0 − 8.0');
    expect(find.text('비교 해제'), findsOneWidget);
  });

  for (final legacy in [false, true]) {
    testWidgets('재실행은 방향이나 하중을 묻지 않고 새 측정으로 이동한다 legacy=$legacy', (
      tester,
    ) async {
      const channel = MethodChannel(
        'com.otis.vibration_checker/sensors_method',
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => true,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      await tester.runAsync(
        () => MeasurementRepository.instance.save(
          _result(
            '20260114-110359',
            DateTime(2026, 1, 14),
            20.0,
            legacy: legacy,
          ),
        ),
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const ResultScreen(id: '20260114-110359'),
          ),
          GoRoute(
            path: '/measuring',
            builder: (_, _) => const Scaffold(body: Text('새 측정 화면')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await _settle(tester);
      await tester.tap(find.text('테스트 재실행'));
      await tester.pumpAndSettle();
      expect(find.text('운전 방향 확인'), findsNothing);
      expect(find.text('현장 정보 확인'), findsNothing);
      expect(find.text('새 측정 화면'), findsOneWidget);
      final site = MeasurementSession.instance.currentSite!;
      expect(site.jobNo, 'J-1');
      expect(site.siteName, '현장');
      expect(site.direction, '');
      expect(site.model, '');
      expect(site.load, '');
      expect(site.analysisType, '');
      final original = await tester.runAsync(
        () => MeasurementRepository.instance.load('20260114-110359'),
      );
      expect(original!.direction, '상승', reason: '기존 기록은 변경하지 않는다');
    });
  }

  testWidgets('방향 미입력 결과는 상승 화살표 대신 측정 구간을 표시한다', (tester) async {
    await tester.runAsync(
      () => MeasurementRepository.instance.save(
        _result(
          '20260114-110359',
          DateTime(2026, 1, 14),
          20.0,
          legacy: true,
        ).copyWith(direction: '', bottomFloor: -2),
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: ResultScreen(id: '20260114-110359')),
    );
    await _settle(tester);
    expect(find.text('measure_J-1 · 현장'), findsOneWidget);
    expect(find.text('측정 구간 · B2층 ~ 8층'), findsOneWidget);
    expect(find.textContaining('→'), findsNothing);
  });

  testWidgets('새 기록은 결과 · 그래프 화면에서 measure 접두어를 표시하지 않는다', (tester) async {
    await tester.runAsync(
      () => MeasurementRepository.instance.save(
        _result(
          '20260114-110359',
          DateTime(2026, 1, 14),
          20,
        ).copyWith(direction: '', prefixFreeNames: true),
      ),
    );
    for (final screen in <Widget>[
      const ResultScreen(id: '20260114-110359'),
      const ResultChartsScreen(id: '20260114-110359'),
    ]) {
      await tester.pumpWidget(MaterialApp(home: screen));
      await _settle(tester);
      expect(find.text('J-1 · 현장'), findsOneWidget);
      expect(find.textContaining('measure_J-1'), findsNothing);
    }
  });

  testWidgets('필수 항목이 빠진 예전 결과는 재실행하지 않고 홈 입력을 안내한다', (tester) async {
    await tester.runAsync(
      () => MeasurementRepository.instance.save(
        _result(
          '20260114-110359',
          DateTime(2026, 1, 14, 11, 3, 59),
          20.0,
          legacy: true,
        ).copyWith(jobNo: ''),
      ),
    );

    await tester.pumpWidget(
      const MaterialApp(home: ResultScreen(id: '20260114-110359')),
    );
    await _settle(tester);
    await tester.tap(find.text('테스트 재실행'));
    await tester.pumpAndSettle();

    expect(find.text('현장 정보 확인'), findsOneWidget);
    expect(find.textContaining('홈에서 빠진 항목을 입력한 뒤 측정하세요'), findsOneWidget);
    expect(find.text('운전 방향 확인'), findsNothing);
  });

  testWidgets('없는 결과는 찾을 수 없다고 알린다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ResultScreen(id: 'none')));
    await _settle(tester);

    expect(find.text('측정 결과를 찾을 수 없습니다.'), findsOneWidget);
    expect(find.text('테스트 재실행'), findsNothing);
  });
}
