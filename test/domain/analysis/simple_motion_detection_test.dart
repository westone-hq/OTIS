import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/analysis/moving_peak_analysis.dart';
import '../../support/moving_run_records.dart';
import '../../support/simple_motion_records.dart';

/// 작성: 2026-12-08 16:02:00 · Codex
/// 함수: main
/// 목적: 빠른 첫 운행 복구와 원래 기록 1초 보호·전처리 중복 제외를 검증한다.
/// 근거: 인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
void main() {
  for (final down in [false, true]) {
    for (final start in [.5, 1.5, 3.0, 5.0]) {
      test('강한 첫 운행은 정지 확인 없이 평가 start=$start down=$down', () {
        final input = syntheticRide(
          down: down,
          legs: [SyntheticLeg(start, 2, 8, 1)],
          bursts: [SyntheticBurst(start + 2.5, start + 3.1, x: 60)],
        );
        final r = assembleMovingGrid(input.grid, 'FAST');
        expect(r.movingAnalysis!.runs, hasLength(1));
        expect(r.xPtp, greaterThan(40));
        expect(r.xExceeded, isTrue);
        expect(r.movingAnalysis!.peaks['x']!.runNumber, 1);
        expect(r.xPtpPositionM, greaterThanOrEqualTo(0));
        expect(r.xPtpPositionM, lessThanOrEqualTo(r.distance!));
      });
    }
  }
  test('보호는 이미 버린 시간을 포함한 원래 기록의 각 1초다', () {
    final speed = List<double>.filled(500, 1);
    final pos = List.generate(500, (i) => i / 100);
    final raw = MovingPeakAnalysis.detectRuns(speed, pos, 100);
    final trimmed = MovingPeakAnalysis.detectRuns(
      speed,
      pos,
      100,
      trimmedEdgeNs: 500000000,
    );
    final fullyTrimmed = MovingPeakAnalysis.detectRuns(
      speed,
      pos,
      100,
      trimmedEdgeNs: 1000000000,
    );
    expect(raw.single.startIndex, 100);
    expect(raw.single.endIndex, 399);
    expect(trimmed.single.startIndex, 50);
    expect(trimmed.single.endIndex, 449);
    expect(fullyTrimmed.single.startIndex, 20);
    expect(fullyTrimmed.single.endIndex, 479);
  });
  test('전처리의 실제 버림 시간은 100Hz 변환 뒤에도 보존한다', () {
    final c = syntheticRide();
    expect(c.grid.gridIntervalNs, 10000000);
    expect(c.grid.trimmedEdgeNs, 500000000);
  });
}
