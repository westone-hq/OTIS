import 'package:vibration_checker/domain/measurement/measurement_result.dart';
import 'package:vibration_checker/domain/session/site_info.dart';

/// 작성: 2026-10-23 00:20:00 · 박건준
/// 수정: 2026-10-27 13:00:00 · 박건준
/// 클래스: MeasurementFile
/// 목적: 측정 한 건이 남기는 산출물 가운데 이름에 운전 방향 · 제번 · 측정
///       ID 를 붙이는 세 가지와, 그 이름의 종류 글자 · 확장자 · 예전 이름.
///       기기 측정 폴더 안 이름과 메일 첨부 이름이 같다(2026-10-27, 예전에는
///       폴더 안 `report.pdf` 를 메일에만 `TUNE_…` 으로 바꿔 붙였다).
///       - `report` — PDF 리포트
///       - `raw` — 로우 데이터(EVIMP1)
///       - `noise` — 현장 소음 녹음(M4A)
///       결과 파일 · 목록 캐시 · 진단 기록 · 안드로이드 원본은 앱만 읽어 이름이
///       고정이다(`MeasurementRepository`).
enum MeasurementFile {
  report('REPORT', 'pdf', 'report.pdf'),
  raw('RAW', 'txt', 'raw.txt'),
  noise('NOISE', 'm4a', 'noise.m4a');

  /// 작성: 2026-10-23 00:20:00 · 박건준
  /// 수정: 2026-10-27 13:00:00 · 박건준
  /// 함수: MeasurementFile
  /// 목적: 종류마다 이름 글자 · 확장자 · 예전 이름을 담는다.
  /// 인자: kind — 이름에 넣는 종류 글자
  ///       extension — 확장자 (점 없이)
  ///       legacyName — 2026-10-27 전 측정 폴더 안 이름. 그 전 측정을 읽을 때
  ///       찾는다
  const MeasurementFile(this.kind, this.extension, this.legacyName);

  /// 이름에 넣는 종류 글자 (`REPORT` · `RAW` · `NOISE`)
  final String kind;

  /// 확장자 (점 없이)
  final String extension;

  /// 2026-10-27 전 측정 폴더 안 이름 (`report.pdf` 등)
  final String legacyName;
}

/// 작성: 2026-10-27 13:00:00 · 박건준
/// 수정: 2026-12-06 19:04:54 · Codex
/// 클래스: MeasurementNaming
/// 목적: 측정 표시 이름과 REPORT · RAW · NOISE 파일 이름을 만든다.
///       새 기록은 접두어를 생략하고 과거 기록은 기존 up · dn · measure를
///       유지한다. 날짜나 파일명으로 새 기록 여부를 추정하지 않는다.
///       기기 파일 · 첨부 이름 · 저장 목록 · 결과 화면이 같은 규칙을 사용한다.
///       메일 제목은 접두부를 빼므로 `MailComposer.subject()`가 별도로 만든다.
/// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림 및 신규 파일명 수정 요청.
abstract final class MeasurementNaming {
  /// 작성: 2026-10-27 13:00:00 · 박건준
  /// 변수: upTag
  /// 목적: 상승 측정 표시.
  static const String upTag = 'up';

  /// 작성: 2026-10-27 13:00:00 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: downTag
  /// 목적: 하강 측정 표시.
  static const String downTag = 'dn';

  /// 수정: 2026-12-06 19:04:54 · Codex
  /// 변수: neutralTag
  /// 목적: 방향이 없는 과거 기록의 중립 접두부.
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림 및 과거 이름 유지 요청.
  static const String neutralTag = 'measure';

  /// 작성: 2026-10-27 13:00:00 · 박건준
  /// 수정: 2026-12-06 19:04:54 · Codex
  /// 함수: directionTag
  /// 목적: 운전 방향을 이름 앞 표시로 바꾼다. 예전 표기("상부 → 하부")도
  ///       하강으로 읽는다(`SiteInfo.isDownward()`).
  /// 인자: direction — 저장된 운전 방향
  /// 반환: 기존 방향이 있으면 `upTag` · `downTag`, 없으면 `neutralTag`
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림 및 과거 이름 유지 요청.
  static String directionTag(String direction) {
    // → 로직 이동: SiteInfo.isDownward()
    if (SiteInfo.isDownward(direction)) return downTag;
    if (direction == SiteInfo.directionUp ||
        direction == '하부 → 상부' ||
        direction == '하부에서 상부로') {
      return upTag;
    }
    // 과거 이름 규칙에서 방향을 모르면 중립 접두부를 유지한다.
    return neutralTag;
  }

  /// 작성: 2026-10-27 13:00:00 · 박건준
  /// 수정: 2026-12-06 19:04:54 · Codex
  /// 함수: title
  /// 목적: 저장 목록 · 결과 머리말 · 비교 줄에서 쓸 측정 이름을 만든다.
  ///       prefixFreeNames가 true인 새 기록만 접두어를 생략한다.
  /// 인자: result — 저장된 측정 결과
  /// 반환: 신규는 제번만, 과거는 기존 `up_제번` · `dn_제번` · `measure_제번`.
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림 및 파일명 수정 요청.
  static String title(MeasurementResult result) =>
      // → 로직 이동: directionTag()
      result.prefixFreeNames
      ? result.jobNo
      : '${directionTag(result.direction)}_${result.jobNo}';

  /// 작성: 2026-10-27 13:00:00 · 박건준
  /// 수정: 2026-12-06 19:04:54 · Codex
  /// 함수: fileName
  /// 목적: 산출물 파일 이름을 만든다. 측정 폴더 안 이름과 메일 첨부 이름이
  ///       같다 — 폴더 안 이름이 모든 측정에서 같으면 받는 쪽이 여러 현장
  ///       파일을 모아 두었을 때 가를 수 없다. 저장할 때는 결과를 만들기 전이라
  ///       결과 대신 세 값을 받는다. 제번 속 파일 이름에 쓸 수 없는 글자는
  ///       `_` 로 바꾼다.
  ///       prefixFreeNames가 true인 새 기록만 접두어를 생략한다.
  /// 인자: file — 산출물 종류
  ///       direction — 운전 방향
  ///       jobNo — 제번
  ///       id — 측정 ID
  ///       prefixFreeNames — 새 이름 규칙이면 true, 과거 기록이면 false
  /// 반환: 신규는 "REPORT_제번_측정ID.pdf", 과거는 기존 접두어를 붙인 이름
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림 및 파일명 수정 요청.
  static String fileName(
    MeasurementFile file, {
    required String direction,
    required String jobNo,
    required String id,
    bool prefixFreeNames = false,
  }) {
    final safeJobNo = jobNo.trim().replaceAll(
      RegExp(r'[^0-9A-Za-z가-힣_-]+'),
      '_',
    ); // 파일 이름에 쓸 수 있게 다듬은 제번
    // → 로직 이동: directionTag()
    final prefix = prefixFreeNames
        ? ''
        : '${directionTag(direction)}_'; // 과거 접두어
    return '$prefix${file.kind}_${safeJobNo}_$id'
        '.${file.extension}';
  }

  /// 작성: 2026-10-27 13:00:00 · 박건준
  /// 수정: 2026-12-06 19:04:54 · Codex
  /// 함수: fileNameOf
  /// 목적: 저장된 측정 결과의 산출물 파일 이름을 만든다(`fileName()`).
  ///       prefixFreeNames가 true인 새 기록만 접두어를 생략한다.
  /// 인자: result — 측정 결과
  ///       file — 산출물 종류
  /// 반환: 신규는 "REPORT_제번_측정ID.pdf", 과거는 기존 접두어를 붙인 이름
  /// 근거: 인용 — 2026-12-06 OTIS 메일 7번 첨부 그림 및 파일명 수정 요청.
  static String fileNameOf(MeasurementResult result, MeasurementFile file) =>
      // → 로직 이동: fileName()
      fileName(
        file,
        direction: result.direction,
        jobNo: result.jobNo,
        id: result.id,
        prefixFreeNames: result.prefixFreeNames,
      );
}
