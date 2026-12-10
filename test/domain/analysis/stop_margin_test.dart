import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/analysis/motion_zones.dart';

import '../../support/reference_records.dart';

/// 작성: 2026-10-22 19:00:00 · 박건준
/// 수정: 2026-12-10 09:35:29 · Codex
/// 함수: main
/// 목적: 운행 끝 뒤 여유(`MeasurementResult.stopMarginSec`)와 Jptp 정지 쪽
///       넓힘이 기록 끝에 막혔는지(`zJptpClippedAtEnd`)를 시험한다.
///       - 합성 구간: 운행 끝 + 넓힘(0.4초)이 마지막 행을 넘으면 막힌다
///       - ride_reference: 정지 뒤 여유 3.57초(점검 표 ±0.02초), 막히지
///         않고 경고 대상도 아니다
/// 근거: 인용 — 2026-12-08 OTIS 요청: 그래프 순서 · PDF 설명 · 평균 삭제 / Z · acc 측정 구간 통일
void main() {
  test('과거 저장 구간의 400ms 확장 표시를 유지한다', () {
    const zones = MotionZones(
      runStartIndex: 100,
      runEndIndex: 970,
      steadyStartIndex: 300,
      steadyEndIndex: 800,
      sampleRate: 100,
      transientPaddingMs: 400,
    ); // 넓힘 40행
    expect(zones.transientPadClippedAtEnd(1011), isFalse, reason: '끝 1010');
    expect(zones.transientPadClippedAtEnd(1010), isTrue, reason: '끝 1009');
  });

  test('ride_reference 의 정지 뒤 여유 (점검 표 ±0.02초)', () {
    final result = assembleRecord(rideReferencePath).result!;
    expect(result.stopMarginSec, closeTo(3.57, 0.02));
    expect(result.zJptpClippedAtEnd, isFalse);
    expect(result.stoppedTooSoon, isFalse);
  });
}
