import 'package:flutter_test/flutter_test.dart';
import 'package:vibration_checker/domain/measurement/measurement_naming.dart';
import 'package:vibration_checker/domain/measurement/measurement_result.dart';

/// 작성: 2026-10-27 13:00:00 · 박건준
/// 함수: _result
/// 목적: 이름 규칙에 넘길 측정 결과. 시계열은 비운다.
/// 인자: direction — 운전 방향
/// 반환: 시험용 측정 결과
MeasurementResult _result(String direction) => MeasurementResult(
  id: '20261027-130000',
  jobNo: '2025F 1234R01',
  siteName: '현장',
  bottomFloor: 1,
  topFloor: 8,
  direction: direction,
  dateTime: DateTime(2026, 10, 27, 13),
  xSeries: const <double>[],
  ySeries: const <double>[],
  zSeries: const <double>[],
  noiseSeries: const <double>[],
  positionSeries: const <double>[],
  speedSeries: const <double>[],
  accelSeries: const <double>[],
  jerkSeries: const <double>[],
);

/// 작성: 2026-10-27 13:00:00 · 박건준
/// 수정: 2026-12-03 16:00:47 · Codex
/// 함수: main
/// 목적: 방향 미입력의 `measure`와 기존 `up` · `dn` 이름 규칙을 검사한다.
///       REPORT · RAW · NOISE 파일명과 이전 고정 이름도 함께 확인한다.
void main() {
  test('방향 미입력은 모든 산출물에 measure를 쓰고 임의 상승으로 만들지 않는다', () {
    for (final direction in ['', '알 수 없음']) {
      final result = _result(direction);
      expect(MeasurementNaming.title(result), 'measure_2025F 1234R01');
      for (final file in MeasurementFile.values) {
        expect(
          MeasurementNaming.fileNameOf(result, file),
          'measure_${file.kind}_2025F_1234R01_20261027-130000.${file.extension}',
        );
      }
    }
  });
  test('사람이 보는 이름은 방향_제번 이다', () {
    expect(MeasurementNaming.title(_result('상승')), 'up_2025F 1234R01');
    expect(MeasurementNaming.title(_result('하부에서 상부로')), 'up_2025F 1234R01');
    expect(MeasurementNaming.title(_result('하강')), 'dn_2025F 1234R01');
    expect(
      MeasurementNaming.title(_result('상부 → 하부')),
      'dn_2025F 1234R01',
      reason: '예전 하강 표기',
    );
  });

  test('파일 이름은 방향_종류_제번_측정ID 이고 제번의 공백은 _ 다', () {
    expect(
      MeasurementNaming.fileNameOf(_result('하강'), MeasurementFile.report),
      'dn_REPORT_2025F_1234R01_20261027-130000.pdf',
    );
    expect(
      MeasurementNaming.fileName(
        MeasurementFile.raw,
        direction: '상승',
        jobNo: ' J/1 ',
        id: 'id',
      ),
      'up_RAW_J_1_id.txt',
    );
    expect(
      MeasurementNaming.fileNameOf(_result('상승'), MeasurementFile.noise),
      endsWith('.m4a'),
    );
  });

  test('예전 이름은 2026-10-27 전 측정 폴더의 고정 이름이다', () {
    expect(MeasurementFile.values.map((f) => f.legacyName), <String>[
      'report.pdf',
      'raw.txt',
      'noise.m4a',
    ]);
  });
}
