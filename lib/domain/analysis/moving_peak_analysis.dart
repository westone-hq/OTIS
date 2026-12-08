import 'dart:math' as math;

import 'package:vibration_checker/domain/analysis/half_cycle.dart';
import 'package:vibration_checker/domain/analysis/motion_zones.dart';
import 'package:vibration_checker/domain/config/capture_config.dart';

/// 작성: 2026-12-08 10:40:44 · Codex
/// 클래스: MovingRun
/// 목적: 정지·경계 여유를 제외한 한 운행의 원본 첨자를 보존한다.
class MovingRun {
  /// 유효 운행만 세는 1부터의 번호
  final int number;

  /// 첫 유효 표본 (포함)
  final int startIndex;

  /// 마지막 유효 표본 (포함)
  final int endIndex;

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: MovingRun
  /// 목적: 검증된 한 운행의 번호와 양 끝을 받는다.
  /// 인자: number, startIndex, endIndex — 원본 격자 기준
  const MovingRun(this.number, this.startIndex, this.endIndex);

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: contains
  /// 목적: 첨자가 이 운행에 속하는지 확인한다.
  bool contains(int index) => index >= startIndex && index <= endIndex;

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: toMap
  /// 목적: 원본 첨자를 저장해 정지를 이어 붙이지 않게 한다.
  Map<String, dynamic> toMap() => {
    'number': number,
    'startIndex': startIndex,
    'endIndex': endIndex,
  };

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: MovingRun.fromMap
  /// 목적: 저장된 유효 운행을 복원한다. 역전된 경계는 실패한다.
  /// 인자: map — 저장된 번호·첨자
  factory MovingRun.fromMap(Map<String, dynamic> map) {
    final run = MovingRun(
      map['number'] as int,
      map['startIndex'] as int,
      map['endIndex'] as int,
    ); // 저장된 구간
    if (run.number < 1 || run.startIndex < 0 || run.endIndex < run.startIndex) {
      throw const FormatException('유효 운행 구간이 잘못되었습니다');
    }
    return run;
  }
}

/// 작성: 2026-12-08 10:40:44 · Codex
/// 클래스: RunPeak
/// 목적: 최대값·반주기 쌍·대표 시점·하부층 기준 위치를 함께 보존한다.
class RunPeak {
  /// 진동 mg, 소음 dBA, acc m/s²
  final double value;

  /// 위치와 라벨을 연결할 원본 첨자
  final int index;

  /// 반주기 쌍의 앞 첨자, 단일 최대면 index
  final int firstIndex;

  /// 반주기 쌍의 뒤 첨자, 단일 최대면 null
  final int? secondIndex;

  /// 선택된 유효 운행 번호
  final int runNumber;

  /// 같은 첨자의 하부층 기준 위치 (m)
  final double positionM;

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: RunPeak
  /// 목적: 같은 후보에서 선택한 값과 첨자·위치를 묶는다.
  /// 인자: value, index, firstIndex, secondIndex, runNumber, positionM — 위 필드
  const RunPeak({
    required this.value,
    required this.index,
    required this.firstIndex,
    this.secondIndex,
    required this.runNumber,
    required this.positionM,
  });

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: toMap
  /// 목적: 그래프가 최대 시점을 다시 검색하지 않도록 저장한다.
  Map<String, dynamic> toMap() => {
    'value': value,
    'index': index,
    'firstIndex': firstIndex,
    'secondIndex': secondIndex,
    'runNumber': runNumber,
    'positionM': positionM,
  };

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: RunPeak.fromMap
  /// 목적: 저장된 선택을 복원하고 비유한 값은 거부한다.
  /// 인자: map — 선택 결과
  factory RunPeak.fromMap(Map<String, dynamic> map) {
    final peak = RunPeak(
      value: (map['value'] as num).toDouble(),
      index: map['index'] as int,
      firstIndex: map['firstIndex'] as int,
      secondIndex: map['secondIndex'] as int?,
      runNumber: map['runNumber'] as int,
      positionM: (map['positionM'] as num).toDouble(),
    ); // 저장된 선택
    if (!peak.value.isFinite ||
        !peak.positionM.isFinite ||
        peak.positionM < 0) {
      throw const FormatException('운행 peak 값이 잘못되었습니다');
    }
    return peak;
  }
}

/// 작성: 2026-12-08 10:40:44 · Codex
/// 클래스: MovingPeakAnalysis
/// 목적: 모든 유효 운행을 독립 평가하고 최대 선택·A95를 같은 운행에서 낸다.
///       Z 정속/Jptp 가감속은 공통 운행 안의 하위 영역으로 유지한다.
/// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
class MovingPeakAnalysis {
  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 변수: version
  /// 목적: 구버전 단일 구간 분석과 구별한다. 구버전은 자동 재분석하지 않는다.
  static const int version = 1;

  /// 유효 운행 목록. 비었으면 운행·위치 정보 없음
  final List<MovingRun> runs;

  /// 최대 후보. x/y/z/jptp/noise/acc, 후보가 없으면 열쇠도 없음
  final Map<String, RunPeak> peaks;

  /// 공통 유효 운행별 반주기 후보를 합친 각 축 A95 (mg)
  final Map<String, double> a95;

  /// 운행별 Z 하위 영역. 정속을 정할 수 없는 운행은 없음
  final Map<int, MotionZones> zones;

  /// 유효 운행 안 소음 평균. 미측정이면 null
  final double? noiseAverage;

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: MovingPeakAnalysis._
  /// 목적: 분석 결과를 외부에서 바꾸지 못하는 묶음으로 받는다.
  /// 인자: runs, peaks, a95, zones, noiseAverage — 위 필드
  MovingPeakAnalysis._(
    List<MovingRun> runs,
    Map<String, RunPeak> peaks,
    Map<String, double> a95,
    Map<int, MotionZones> zones,
    this.noiseAverage,
  ) : runs = List.unmodifiable(runs),
      peaks = Map.unmodifiable(peaks),
      a95 = Map.unmodifiable(a95),
      zones = Map.unmodifiable(zones);

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 수정: 2026-12-08 15:54:55 · Codex
  /// 함수: methodLabel
  /// 목적: 저장 진단에 실제 운행 문턱과 여유를 남긴다.
  /// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
  ///       인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
  static String get methodLabel =>
      'movingPeaks(v$version,'
      'enter${CaptureConfig.analysisEnterSpeedMps},exit${CaptureConfig.analysisExitSpeedMps},'
      'min${CaptureConfig.analysisMinimumRunMs}ms,travel${CaptureConfig.analysisMinimumTravelM}m,'
      'inset${CaptureConfig.analysisBoundaryInsetMs}ms,guard${CaptureConfig.analysisCaptureGuardMs}ms)';

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 수정: 2026-12-08 15:54:55 · Codex
  /// 함수: detectRuns
  /// 목적: 속도에서 모든 독립 운행을 찾는다. 사전 정지 확인으로 첫 운행을 버리지 않는다.
  ///       원래 기록의 양 끝 1초 보호에 전처리에서 이미 버린 시간을 포함한다.
  ///       적분 속도가 떠 있는 정지를 별도로 보정하거나 제외하지는 않는다.
  /// 인자: speed — 원래 속도 (m/s), position — 원래 하부층 위치 (m), rate — Hz
  ///       trimmedEdgeNs — 격자 생성에서 이미 버린 한쪽 끝 시간 (ns)
  /// 반환: 유효 운행. 적분·total·최대 속도는 바꾸지 않는다.
  /// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
  ///       인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
  static List<MovingRun> detectRuns(
    List<double> speed,
    List<double> position,
    double rate, {
    int trimmedEdgeNs = 0,
  }) {
    if (!rate.isFinite || rate <= 0) return const [];
    final n = math.min(speed.length, position.length); // 대응 가능한 표본 수
    final inset = (CaptureConfig.analysisBoundaryInsetMs * rate / 1000).ceil();
    final remainingGuardNs = math.max(
      0,
      CaptureConfig.analysisCaptureGuardMs * 1000000 - trimmedEdgeNs,
    ); // 이미 제외한 시간과 합쳐 원래 기록의 앞뒤 각 1초
    final guard = (remainingGuardNs * rate / 1000000000).ceil();
    final minimum = (CaptureConfig.analysisMinimumRunMs * rate / 1000).ceil();
    final runs = <MovingRun>[]; // 독립된 운행
    var start = -1; // 문턱 진입 첨자
    var sign = 0; // 현재 운행 부호
    void finish(int last) {
      final s = math.max(start + inset, guard); // 시작 보호 안쪽
      final e = math.min(last - inset, n - 1 - guard); // 끝 보호 안쪽
      if (e - s < minimum) return;
      var travel = 0.0; // 이 운행 안 누적 이동량 (m)
      for (var j = s; j <= e; j++) {
        travel += speed[j].abs() / rate;
      }
      if (travel < CaptureConfig.analysisMinimumTravelM) return;
      runs.add(MovingRun(runs.length + 1, s, e));
    }

    for (var i = 0; i < n; i++) {
      final v = speed[i]; // 부호 있는 원래 속도
      final valid = v.isFinite && position[i].isFinite && position[i] >= 0;
      final direction = v > 0 ? 1 : -1; // 0은 문턱에서 제외
      if (start >= 0 &&
          (!valid ||
              v.abs() < CaptureConfig.analysisExitSpeedMps ||
              direction != sign)) {
        finish(i - 1);
        start = -1;
      }
      if (start < 0 &&
          valid &&
          v.abs() >= CaptureConfig.analysisEnterSpeedMps) {
        start = i;
        sign = direction;
      }
    }
    if (start >= 0) finish(n - 1);
    return runs;
  }

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 수정: 2026-12-08 15:54:55 · Codex
  /// 함수: evaluate
  /// 목적: 운행별 후보를 원본 첨자 그대로 비교한다. 정지를 이어 붙이지 않는다.
  ///       A95는 각 운행 반주기 후보 전체의 95백분위이며 A95끼리 평균내지 않는다.
  /// 인자: speed, position, accelSmooth, accelChart — 원래 운동량,
  ///       axes — 가중 x/y/z, noise — dBA, rate — Hz, enabled — 가중 가능 여부
  ///       trimmedEdgeNs — 양 끝 보호에서 중복 차감하지 않을 전처리 시간 (ns)
  /// 반환: 구간·최대 선택·A95. 운행 없음은 빈 선택으로 정상 반환한다.
  /// 근거: 인용 — 2026-12-08 OTIS 통화: pos 값이 최하층 기준 운행 중 peak 위치와 맞아야 함
  ///       인용 — 2026-12-08 최종 점검: 빠른 출발 첫 운행 누락 해결(1초 정지 확인 삭제)
  static MovingPeakAnalysis evaluate({
    required List<double> speed,
    required List<double> position,
    required List<double> accelSmooth,
    required List<double> accelChart,
    required Map<String, List<double>> axes,
    required List<double> noise,
    required double rate,
    bool enabled = true,
    int trimmedEdgeNs = 0,
  }) {
    // → 로직 이동: detectRuns()
    final runs = enabled
        ? detectRuns(speed, position, rate, trimmedEdgeNs: trimmedEdgeNs)
        : <MovingRun>[];
    final peaks = <String, RunPeak>{}; // 전 운행 중 최대
    final values = <String, List<double>>{}; // 각 축 A95 후보
    final zones = <int, MotionZones>{}; // 운행별 Z 영역
    var noiseSum = 0.0; // 유효 소음 합
    var noiseCount = 0; // 유효 소음 개수
    void choose(String key, RunPeak candidate, {bool absolute = false}) {
      final old = peaks[key]; // 현재 최대
      if (old == null ||
          (absolute
              ? candidate.value.abs() > old.value.abs()
              : candidate.value > old.value)) {
        peaks[key] = candidate;
      }
    }

    void pair(String key, List<double> series, MovingRun run, int s, int e) {
      // → 로직 이동: _pairs()
      for (final p in _pairs(series, s, e)) {
        final index = series[p.firstIndex].abs() >= series[p.secondIndex].abs()
            ? p.firstIndex
            : p.secondIndex; // 위치와 라벨이 공유할 봉우리
        choose(
          key,
          RunPeak(
            value: p.value,
            index: index,
            firstIndex: p.firstIndex,
            secondIndex: p.secondIndex,
            runNumber: run.number,
            positionM: position[index],
          ),
        );
      }
    }

    for (final run in runs) {
      final s = run.startIndex; // 공통 운행 시작
      final e = run.endIndex; // 공통 운행 끝
      for (final entry in axes.entries) {
        // → 로직 이동: _pairs()
        (values[entry.key] ??= []).addAll(
          _pairs(entry.value, s, e).map((p) => p.value),
        );
        if (entry.key != 'z') pair(entry.key, entry.value, run, s, e);
      }
      if (e < accelSmooth.length) {
        // → 로직 이동: MotionZones.of()
        final local = MotionZones.of(
          speed.sublist(s, e + 1),
          accelSmooth.sublist(s, e + 1),
          rate,
        ).zones; // 필터 재실행 없이 영역만 판별
        if (local != null) {
          final zone = MotionZones(
            runStartIndex: s,
            runEndIndex: e,
            steadyStartIndex: s + local.steadyStartIndex,
            steadyEndIndex: s + local.steadyEndIndex,
            sampleRate: rate,
          );
          zones[run.number] = zone;
          pair(
            'z',
            axes['z']!,
            run,
            zone.steadyStartIndex,
            zone.steadyEndIndex,
          );
          pair('jptp', axes['z']!, run, s, zone.steadyStartIndex - 1);
          pair('jptp', axes['z']!, run, zone.steadyEndIndex + 1, e);
        }
      }
      for (var i = s; i <= e; i++) {
        if (i < noise.length && noise[i].isFinite && noise[i] > 0) {
          noiseSum += noise[i];
          noiseCount++;
          choose(
            'noise',
            RunPeak(
              value: noise[i],
              index: i,
              firstIndex: i,
              runNumber: run.number,
              positionM: position[i],
            ),
          );
        }
        if (i < accelChart.length &&
            accelChart[i].isFinite &&
            accelChart[i] != 0) {
          choose(
            'acc',
            RunPeak(
              value: accelChart[i],
              index: i,
              firstIndex: i,
              runNumber: run.number,
              positionM: position[i],
            ),
            absolute: true,
          );
        }
      }
    }
    final a95 = <String, double>{}; // 각 축 전체 유효 후보의 95백분위
    for (final entry in values.entries) {
      if (entry.value.isEmpty) continue;
      entry.value.sort();
      a95[entry.key] = entry.value[(0.95 * entry.value.length).ceil() - 1];
    }
    return MovingPeakAnalysis._(
      runs,
      peaks,
      a95,
      zones,
      noiseCount == 0 ? null : noiseSum / noiseCount,
    );
  }

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: _pairs
  /// 목적: 한 유효 구간의 유한 표본만으로 반주기를 만든다. 결측을 건너 잇지 않는다.
  /// 인자: series — 가중 진동, start/end — 포함 경계
  /// 반환: 독립 연속 구간별 P2P 후보
  static Iterable<HalfCyclePeakToPeak> _pairs(
    List<double> series,
    int start,
    int end,
  ) sync* {
    final last = math.min(end, series.length - 1); // 있는 표본까지만
    var from = start; // 현재 유한 구간 시작
    for (var i = start; i <= last + 1; i++) {
      if (i <= last && series[i].isFinite) continue;
      if (i - from >= 2) {
        // → 로직 이동: HalfCycle.peakToPeaks()
        yield* HalfCycle.peakToPeaks(series, start: from, end: i - 1);
      }
      from = i + 1;
    }
  }

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: toMap
  /// 목적: 분석 버전·운행·선택 시점을 결과 및 요약에 보존한다.
  Map<String, dynamic> toMap() => {
    'version': version,
    'runs': [for (final run in runs) run.toMap()],
    'peaks': {for (final e in peaks.entries) e.key: e.value.toMap()},
    'a95': a95,
    'zones': {for (final e in zones.entries) '${e.key}': e.value.toMap()},
    'noiseAverage': noiseAverage,
  };

  /// 작성: 2026-12-08 10:40:44 · Codex
  /// 함수: MovingPeakAnalysis.fromMap
  /// 목적: 저장된 분석을 그대로 복원한다. 모르는 버전·구간 밖 peak는 실패한다.
  /// 인자: map — 저장한 분석 정보
  factory MovingPeakAnalysis.fromMap(Map<String, dynamic> map) {
    if (map['version'] != version) {
      throw const FormatException('지원하지 않는 운행 분석 버전');
    }
    final runs = [
      for (final r in map['runs'] as List)
        MovingRun.fromMap(Map<String, dynamic>.from(r as Map)),
    ]; // 저장 구간
    for (var i = 0; i < runs.length; i++) {
      if (runs[i].number != i + 1 ||
          (i > 0 && runs[i].startIndex <= runs[i - 1].endIndex)) {
        throw const FormatException('운행 구간 순서가 잘못되었습니다');
      }
    }
    final peaks = <String, RunPeak>{
      for (final e in (map['peaks'] as Map).entries)
        e.key as String: RunPeak.fromMap(
          Map<String, dynamic>.from(e.value as Map),
        ),
    };
    for (final p in peaks.values) {
      if (p.runNumber < 1 || p.runNumber > runs.length) {
        throw const FormatException('peak 운행 번호가 잘못되었습니다');
      }
      final run = runs[p.runNumber - 1]; // 이 peak의 구간
      if (!run.contains(p.index) ||
          !run.contains(p.firstIndex) ||
          (p.secondIndex != null && !run.contains(p.secondIndex!))) {
        throw const FormatException('peak가 운행 구간 밖입니다');
      }
    }
    return MovingPeakAnalysis._(
      runs,
      peaks,
      {
        for (final e in (map['a95'] as Map).entries)
          e.key as String: (e.value as num).toDouble(),
      },
      {
        for (final e in (map['zones'] as Map).entries)
          int.parse(e.key as String): MotionZones.fromMap(
            Map<String, dynamic>.from(e.value as Map),
          ),
      },
      (map['noiseAverage'] as num?)?.toDouble(),
    );
  }
}
