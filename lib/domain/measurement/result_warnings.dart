import 'package:vibration_checker/domain/measurement/measurement_result.dart';

/// 작성: 2026-10-22 19:00:00 · 박건준
/// 수정: 2026-12-08 11:07:57 · Codex
/// 함수: resultWarnings
/// 목적: 기존 종료 여유·기준선 경고와 유효 운행 없음 안내를 반환한다.
///       새 분석의 구간이 비면 위치 정보 없음을 알리고 임의로 정상 판정하지 않는다.
/// 인자: result — 측정 결과
/// 반환: 표시할 안내 목록
/// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
List<String> resultWarnings(MeasurementResult result) => <String>[
  if (result.movingAnalysis != null && result.movingAnalysis!.runs.isEmpty)
    '위치 정보 없음 — 유효한 운행 구간이 없습니다.',
  if (result.stoppedTooSoon) '정지 후 1초 이상 기다린 뒤 종료하세요 — 끝부분 값이 부정확할 수 있습니다',
  if (result.baselineContaminated) '시작 후 2초 기다린 뒤 출발하세요 — 측정 시작 직후에 움직임이 있었습니다',
];
