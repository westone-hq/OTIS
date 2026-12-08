import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:vibration_checker/adapter/storage/measurement_repository.dart';
import 'package:vibration_checker/adapter/storage/storage_file_access.dart';
import 'package:vibration_checker/domain/measurement/measurement_naming.dart';
import 'package:vibration_checker/service/mail_service.dart';

import '../support/motion_report_records.dart';

/// 작성: 2026-12-06 19:04:54 · Codex
/// 클래스: _Paths
/// 목적: 실제 파일을 쓰되 기기 측정 대신 테스트 임시 폴더만 사용한다.
/// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림 및 파일명 호환 검증
class _Paths extends PathProviderPlatform {
  final String root; // 이번 테스트의 임시 기준 경로

  /// 작성: 2026-12-06 19:04:54 · Codex
  /// 함수: _Paths
  /// 목적: 임시 기준 경로를 담는다.
  /// 인자: root — 임시 폴더 경로
  _Paths(this.root);

  /// 작성: 2026-12-06 19:04:54 · Codex
  /// 함수: getExternalStoragePath
  /// 목적: 외장 저장소를 격리한 임시 경로로 바꾼다.
  /// 반환: 테스트 경로
  @override
  Future<String?> getExternalStoragePath() async => root;

  /// 작성: 2026-12-06 19:04:54 · Codex
  /// 함수: getTemporaryPath
  /// 목적: 실제 메일 발송 없이 첨부 사본을 격리한다.
  /// 반환: 테스트 경로
  @override
  Future<String?> getTemporaryPath() async => root;
}

/// 작성: 2026-12-06 19:04:54 · Codex
/// 수정: 2026-12-08 16:22:00 · Codex
/// 함수: main
/// 목적: 새 이름과 과거 3종 접두어의 조회 · 캐시 · 재생성 · 첨부를 함께 검증한다.
/// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림 및 파일명 호환 검증
///       인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
///       최종 호환 시험에서 Windows 임시 PDF 공유 잠금 오류 32가 재현되어
///       기존 StorageFileAccess 제한 재시도만 적용한다. 검증 내용은 유지한다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final repo = MeasurementRepository.instance; // 제품 저장 경로 그대로 사용한다
  late Directory temp;
  late PathProviderPlatform previous;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('otis_naming_');
    previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(temp.path);
  });
  tearDown(() async {
    PathProviderPlatform.instance = previous;
    await StorageFileAccess.retry(() => temp.delete(recursive: true));
  });
  for (final (direction, fresh, prefix) in [
    ('상승', false, 'up_'),
    ('하강', false, 'dn_'),
    ('', false, 'measure_'),
    ('', true, ''),
  ]) {
    test('$prefix 기록은 이름 · JSON을 유지하며 PDF 재생성 및 메일 준비가 된다', () async {
      final original = motionReportRecord().copyWith(
        direction: direction,
        prefixFreeNames: fresh,
      );
      final dir = await repo.save(original);
      final json = File('${dir.path}/result.json');
      final before = await json.readAsString();
      for (final kind in MeasurementFile.values) {
        final expected =
            '$prefix${kind.kind}_J-20261206_virtual_up.${kind.extension}';
        expect(MeasurementNaming.fileNameOf(original, kind), expected);
        final file = File('${dir.path}/$expected');
        await file.writeAsString('existing ${kind.kind}');
        expect((await repo.findFile(original, kind))!.path, file.path);
      }
      final cached = (await repo.ensureReportPdf(original.id))!;
      expect(await cached.readAsString(), 'existing REPORT');
      await StorageFileAccess.retry(
        () => cached.delete(),
      ); // 임시 PDF 공유 잠금만 제한 재시도
      final pdf = (await repo.ensureReportPdf(original.id))!;
      expect(
        pdf.uri.pathSegments.last,
        '${prefix}REPORT_J-20261206_virtual_up.pdf',
      );
      final bytes = await pdf.readAsBytes();
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      final email = await MailService.buildJobEmail(
        jobId: original.id,
        items: MeasurementFile.values.toSet(),
        recipients: ['test@example.com'],
      );
      expect(email.attachmentPaths, hasLength(3));
      for (final kind in MeasurementFile.values) {
        final name =
            '$prefix${kind.kind}_J-20261206_virtual_up.${kind.extension}';
        expect(
          email.attachmentPaths!.any(
            (p) => p.endsWith('/$name') || p.endsWith('\\$name'),
          ),
          isTrue,
        );
        expect(email.body, contains(name));
      }
      expect(await File(email.attachmentPaths!.first).readAsBytes(), bytes);
      expect(await json.readAsString(), before);
      final listed = (await repo.list()).single;
      expect(listed.prefixFreeNames, fresh, reason: 'summary에도 새 규칙이 보존된다');
      expect(
        MeasurementNaming.title(listed),
        '${fresh ? '' : prefix}J-20261206',
      );
      expect(jsonEncode((await repo.load(original.id))!.toMap()), before);
    });
  }
}
