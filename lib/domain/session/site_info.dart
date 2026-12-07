import 'package:vibration_checker/domain/measurement/measurement_result.dart';

/// 작성: 2026-10-04 13:31:53 · 박건준
/// 수정: 2026-12-03 16:00:47 · Codex
/// 클래스: SiteFieldError
/// 목적: 제번 · 현장명 · 층수 검사와 예전 하중 데이터의 숫자 오류를 구분한다.
///       홈은 남아 있는 필수 입력의 오류를 보고 첫 오류 칸으로 이동한다.
///       `loadMissing`은 이전 오류 문구와의 호환을 위해 남긴 값이며,
///       현재 `validate()`는 하중 미입력에 이 오류를 반환하지 않는다.
enum SiteFieldError {
  jobNoMissing,
  siteNameMissing,
  loadMissing,
  loadNotNumber,
  floorMissing,
  floorNotNumber,
  floorNotAscending,
}

/// 작성: 2026-07-04 15:04:38 · 박건준
/// 수정: 2026-12-03 16:00:47 · Codex
/// 클래스: SiteInfo
/// 목적: 측정 현장 정보. 홈 화면에서 입력받아 `MeasurementSession` 에
///       싣고, 저장할 때 `MeasurementAssembler` 가 측정 결과로 옮긴다.
class SiteInfo {
  /// 작성: 2026-10-04 13:31:53 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: directionUp
  /// 목적: 기존 상승 기록을 읽고 파일 이름을 유지하기 위한 방향 표기.
  ///       새 홈 입력과 재실행에서는 이 값을 기본 방향으로 사용하지 않는다.
  static const String directionUp = '상승';

  /// 작성: 2026-10-04 13:31:53 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: directionDown
  /// 목적: 기존 하강 기록의 방향 표기. 새 측정에서는 방향을 입력받지 않는다.
  static const String directionDown = '하강';

  /// 작성: 2026-10-04 16:44:32 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: modelOptions
  /// 목적: 이전 빌드가 저장한 엘리베이터 기종을 읽기 위한 유효값 목록.
  ///       새 홈 화면에는 기종 선택칸이 없으며 이 목록의 값을 자동 입력하지 않는다.
  /// 근거: 인용 — 2026-10-04 사용자 지정 목록. 2026-12-03 기종 입력 삭제.
  static const List<String> modelOptions = <String>[
    '줄-로우프, 2:1',
    '줄-로우프, 1:1',
    'Gen2',
    '유압',
    '기타',
  ];

  /// 작성: 2026-10-04 16:44:32 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: defaultModel
  /// 목적: 이전 기종 데이터가 유효 목록에 없을 때 쓰는 호환 기본값.
  ///       새 홈 입력과 재실행은 기종을 명시적으로 비워 이 값을 저장하지 않는다.
  static const String defaultModel = 'Gen2';

  /// 작성: 2026-10-13 13:17:56 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: loadUnit
  /// 목적: 제공된 기존 하중 숫자를 결과로 옮길 때 적용하는 고정 단위(kg).
  ///       현재 홈에는 하중 입력칸이 없고 새 결과의 하중 · 단위는 null이다.
  /// 근거: 인용 — 2026-10-13 kg 고정, 2026-12-03 하중 입력 삭제.
  static const String loadUnit = 'kg';

  /// 작성: 2026-10-11 16:58:59 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: loadUnitReportLabels
  /// 목적: 저장된 하중 단위의 리포트 표기. 하중은 환산하지 않고 입력 숫자
  ///       뒤에 이 말을 붙여 변환한다("2000 킬로그램"). 현재 PDF는 이 칸을 그리지 않는다.
  ///       - `kg` — 제공된 하중에 적용하는 기존 단위(`loadUnit`)
  ///       - `lb` — 단위를 고를 수 있던 빌드(2026-10-11 ~ 10-13)로 저장한
  ///         예전 결과. 저장된 값을 바꾸지 않고 그 단위로 찍는다
  /// 근거: 인용 — "킬로그램" 은 원본 TUNE 리포트 H6N1AP65.pdf(저장소 밖 보관, 실제 현장
  ///       리포트) 1쪽 머리말 "2000 킬로그램" 표기.
  ///       "파운드" 는 2026-10-08 사용자 지정("4400 파운드").
  ///       lb 를 남긴 것은 그 빌드(5a517e5)를 2026-10-13 테스트 폰에
  ///       설치했기 때문이다
  ///       미확인: 그 폰에 lb 로 저장한 결과가 실제로 있는지 — 없으면 `lb`
  ///       를 지운다
  static const Map<String, String> loadUnitReportLabels = <String, String>{
    'kg': '킬로그램',
    'lb': '파운드',
  };

  /// 작성: 2026-10-11 16:58:59 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: analysisTypeOptions
  /// 목적: 이전 빌드의 해석 종류를 읽기 위한 유효값 목록.
  ///       해석 종류는 지표 계산 방식을 바꾸지 않으며 현재 홈에서는 받지 않는다.
  /// 근거: 인용 — 2026-10-08 사용자 지정 목록. 2026-12-03 분석 내용 삭제.
  static const List<String> analysisTypeOptions = <String>[
    '일반',
    '층간 시험',
    '문 열림 사이클',
    '브레이크 기능',
    '사이클 저크(가속도증가율) 테스트',
  ];

  /// 작성: 2026-10-27 11:00:00 · 박건준
  /// 변수: basementPrefix
  /// 목적: 지하층 표기 머리글자. "B1" 은 지하 1층이고 저장 값은 -1 이다.
  ///       입력 · 결과 화면 · 메일 · 리포트가 모두 이 표기를 쓴다
  ///       (`parseFloor()` · `floorLabel()`).
  /// 근거: 인용 — 2026-10-27 사용자 결정 "지하층 표기는 B1 B2 형식으로"
  static const String basementPrefix = 'B';

  /// 작성: 2026-10-11 16:58:59 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 변수: defaultAnalysisType
  /// 목적: 이전 해석 종류를 읽을 때 쓰는 호환 기본값.
  ///       새 측정은 해석 종류를 명시적으로 비워 이 값을 저장하지 않는다.
  /// 근거: 인용 — 이전 서식의 "층간 시험" 표기를 보존한다.
  static const String defaultAnalysisType = '층간 시험';

  /// 제번
  final String jobNo;

  /// 현장명
  final String siteName;

  /// 최하층. 입력한 층 표기 그대로 (예: "1", 지하 1층 "B1"). 숫자로 바꾸는
  /// 일은 `parseFloor()` 가 한다
  final String bottomFloor;

  /// 최상층. 입력한 층 표기 그대로 (예: "8")
  final String topFloor;

  /// 기존 기록은 `directionUp` 또는 `directionDown`, 신규 측정은 빈 문자열.
  final String direction;

  /// 기존 기종. 현재 홈 입력과 재실행에서는 빈 문자열.
  final String model;

  /// 하중. 입력한 문자열 그대로 (예: "2000", "1.5"). 숫자로 바꾸는 일은
  /// 저장할 때 한다. 입력하지 않았으면 빈 문자열
  final String load;

  /// 기존 해석 종류. 현재 홈 입력과 재실행에서는 빈 문자열.
  final String analysisType;

  /// 추가 참고사항. 메일 본문에 들어간다. 비워 둘 수 있다
  final String notes;

  /// 작성: 2026-07-04 15:04:38 · 박건준
  /// 수정: 2026-10-27 11:00:00 · 박건준
  /// 함수: SiteInfo
  /// 목적: 입력받은 현장 정보 값을 그대로 담는 생성자. 주소 · 우편번호는
  ///       2026-10-27 사용자 지시로 받지 않는다.
  /// 인자: jobNo — 제번
  ///       siteName — 현장명
  ///       bottomFloor — 최하층
  ///       topFloor — 최상층
  ///       direction — 방향
  ///       model — 엘리베이터 모델명
  ///       load — 하중 입력 문자열 (`loadUnit` 단위). 안 주면 빈 문자열
  ///       analysisType — 해석 종류. 안 주면 `defaultAnalysisType`
  ///       notes — 추가 참고사항. 안 주면 빈 문자열
  const SiteInfo({
    required this.jobNo,
    required this.siteName,
    required this.bottomFloor,
    required this.topFloor,
    required this.direction,
    required this.model,
    this.load = '',
    this.analysisType = defaultAnalysisType,
    this.notes = '',
  });

  /// 작성: 2026-10-04 16:44:32 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: SiteInfo.fromMap
  /// 목적: 기기에 남은 마지막 현장 입력을 읽고 참고사항은 비운다.
  ///       명시적인 빈 방향 · 기종 · 해석 종류는 그대로 보존한다.
  ///       예전 기종 · 해석 종류의 잘못된 값은 기존 호환 기본값으로 읽지만,
  ///       홈은 그 삭제된 항목을 입력칸에 복원하거나 새 측정에 재사용하지 않는다.
  ///       이전 주소 · 우편번호 · 하중 단위 항목은 복원하지 않는다.
  /// 인자: map — `toMap()`으로 저장한 마지막 현장 입력
  /// 반환: 되읽은 현장 정보
  factory SiteInfo.fromMap(Map<String, String?> map) {
    return SiteInfo(
      jobNo: map['jobNo'] ?? '',
      siteName: map['siteName'] ?? '',
      bottomFloor: map['bottomFloor'] ?? '',
      topFloor: map['topFloor'] ?? '',
      // → 로직 이동: _knownDirection()
      direction: _knownDirection(map['direction']),
      model: _knownModel(map['model']), // → 로직 이동: _knownModel()
      load: map['load'] ?? '',
      // → 로직 이동: _knownOption()
      analysisType: _knownOption(
        map['analysisType'],
        analysisTypeOptions,
        defaultAnalysisType,
      ),
    );
  }

  /// 작성: 2026-10-04 18:15:24 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: SiteInfo.fromResult
  /// 목적: 저장 결과의 현장 정보를 읽어 재실행에 필요한 제번 · 현장명 · 층수를 얻는다.
  ///       단위가 kg가 아닌 과거 하중은 숫자를 그대로 kg로 재사용하지 않도록 비운다.
  ///       재실행 호출부는 읽은 뒤 방향 · 기종 · 하중 · 해석 종류도 비운다.
  ///       층수는 `floorLabel()`로 B 표기를 복원하고 참고사항은 복원하지 않는다.
  /// 인자: result — 저장된 측정 결과
  /// 반환: 기존 현장 정보. 하중 미입력은 현재 필수 검사 대상이 아니다.
  factory SiteInfo.fromResult(MeasurementResult result) {
    return SiteInfo(
      jobNo: result.jobNo,
      siteName: result.siteName,
      // → 로직 이동: floorLabel()
      bottomFloor: floorLabel(result.bottomFloor),
      topFloor: floorLabel(result.topFloor), // → 로직 이동: floorLabel()
      // → 로직 이동: _knownDirection()
      direction: _knownDirection(result.direction),
      model: _knownModel(result.model), // → 로직 이동: _knownModel()
      load: result.load == null || result.loadUnit != loadUnit
          ? ''
          : loadText(result.load!), // → 로직 이동: loadText()
      // → 로직 이동: _knownOption()
      analysisType: _knownOption(
        result.analysisType,
        analysisTypeOptions,
        defaultAnalysisType,
      ),
    );
  }

  /// 작성: 2026-10-11 19:09:59 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: copyWith
  /// 목적: 지정한 항목만 바꾼 현장 정보 사본을 만든다.
  ///       재실행은 제번 · 현장명 · 측정 구간을 보존하고 삭제한 항목을 비울 때 쓴다.
  /// 인자: 생성자 `SiteInfo`와 같다. 생략한 값은 유지하고 빈 문자열은 그대로 반영한다.
  /// 반환: 새 현장 정보
  SiteInfo copyWith({
    String? jobNo,
    String? siteName,
    String? bottomFloor,
    String? topFloor,
    String? direction,
    String? model,
    String? load,
    String? analysisType,
    String? notes,
  }) {
    return SiteInfo(
      jobNo: jobNo ?? this.jobNo,
      siteName: siteName ?? this.siteName,
      bottomFloor: bottomFloor ?? this.bottomFloor,
      topFloor: topFloor ?? this.topFloor,
      direction: direction ?? this.direction,
      model: model ?? this.model,
      load: load ?? this.load,
      analysisType: analysisType ?? this.analysisType,
      notes: notes ?? this.notes,
    );
  }

  /// 작성: 2026-10-21 15:20:00 · 박건준
  /// 함수: isDownward
  /// 목적: 저장된 운전 방향이 하강인지 본다. 예전 표기("상부 → 하부")도
  ///       하강으로 읽는다(`_knownDirection()` 과 같은 규칙).
  /// 인자: direction — 저장된 운전 방향
  /// 반환: 하강이면 true
  static bool isDownward(String direction) =>
      // → 로직 이동: _knownDirection()
      _knownDirection(direction) == directionDown;

  /// 작성: 2026-10-21 23:20:00 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: startStopFloors
  /// 목적: 방향이 저장된 기존 기록의 출발층 · 도착층 순서를 복원한다.
  ///       하강이면 최상층에서 시작한다. 방향 미입력을 자동 판별하지 않는다.
  ///       결과 화면은 방향이 없는 새 기록에 이 순서를 운전 방향으로 표시하지 않고
  ///       `최하층 ~ 최상층` 측정 구간을 별도로 표시한다.
  /// 인자: direction — 기존 방향, bottomFloor/topFloor — 최하층 · 최상층
  /// 반환: 하강은 (최상층, 최하층), 그 밖에는 (최하층, 최상층)
  static (int start, int stop) startStopFloors(
    String direction,
    int bottomFloor,
    int topFloor,
  ) =>
      // → 로직 이동: isDownward()
      isDownward(direction) ? (topFloor, bottomFloor) : (bottomFloor, topFloor);

  /// 작성: 2026-10-04 18:15:24 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: _knownDirection
  /// 목적: 기존 상승 · 하강 표기를 정규화하고 미입력 · 알 수 없는 값은 비운다.
  ///       예전 "상부 → 하부", "하부 → 상부", "하부에서 상부로"도 읽는다.
  /// 인자: saved — 저장된 방향. 없으면 null
  /// 반환: `directionUp` · `directionDown` 또는 빈 문자열
  static String _knownDirection(String? saved) =>
      saved == directionDown || saved == '상부 → 하부'
      ? directionDown
      : saved == directionUp || saved == '하부 → 상부' || saved == '하부에서 상부로'
      ? directionUp
      : '';

  /// 작성: 2026-10-04 18:15:24 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: _knownModel
  /// 목적: 이전 기종을 유효 목록에 맞추되 명시적인 빈 값은 보존한다.
  ///       null이나 알 수 없는 과거 값의 호환 기본값은 `defaultModel`이다.
  /// 인자: saved — 이전 기종 또는 명시적인 빈 문자열
  /// 반환: 빈 문자열 또는 `modelOptions`의 값
  static String _knownModel(String? saved) => saved == ''
      ? ''
      : modelOptions.contains(saved)
      ? saved!
      : defaultModel;

  /// 작성: 2026-10-11 16:58:59 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: _knownOption
  /// 목적: 이전 선택값을 유효 목록에 맞추되 명시적인 빈 값은 보존한다.
  /// 인자: saved — 이전 값, options — 유효값 목록
  ///       fallback — null · 알 수 없는 과거 값에 적용할 호환 기본값
  /// 반환: 빈 문자열 · 유효값 · 호환 기본값 가운데 하나
  static String _knownOption(
    String? saved,
    List<String> options,
    String fallback,
  ) => saved == ''
      ? ''
      : options.contains(saved)
      ? saved!
      : fallback;

  /// 작성: 2026-10-27 11:00:00 · 박건준
  /// 함수: parseFloor
  /// 목적: 층 표기를 층 번호로 바꾼다. 층을 받아들이는 기준을 한 곳에 둔다
  ///       — 홈 화면 검사(`validate()`)와 저장할 때 변환
  ///       (`MeasurementAssembler.assemble()`)이 둘 다 이 함수를 쓴다.
  ///       - "1" · "12" — 지상층
  ///       - "B1" · "b2" — 지하층. 음수로 바꾼다(B1 → -1)
  ///       - "-1" — 지하층 표기를 정하기 전 빌드가 받은 값. 기기에 남은
  ///         입력이 그대로 통과하게 읽는다
  ///       0층은 없으므로 받지 않는다.
  /// 인자: text — 층 입력 문자열. 앞뒤 공백은 지우고 본다
  /// 반환: 층 번호(지하는 음수). 층 표기가 아니면 null
  static int? parseFloor(String text) {
    final match = RegExp(
      '^($basementPrefix|-)?([0-9]+)\$',
      caseSensitive: false,
    ).firstMatch(text.trim()); // 지하 표시 · 숫자, 맞지 않으면 null
    if (match == null) return null;
    final number = int.parse(match.group(2)!); // 층 숫자 (부호 없이)
    if (number == 0) return null;
    return match.group(1) == null ? number : -number;
  }

  /// 작성: 2026-10-27 11:00:00 · 박건준
  /// 함수: floorLabel
  /// 목적: 층 번호를 화면 · 메일 · 리포트에 적을 층 표기로 바꾼다. 지하는
  ///       `basementPrefix` 를 붙인다(-1 → "B1").
  /// 인자: floor — 층 번호 (지하는 음수)
  /// 반환: 층 표기 (예: "8", "B1")
  static String floorLabel(int floor) =>
      floor < 0 ? '$basementPrefix${-floor}' : '$floor';

  /// 작성: 2026-10-11 17:26:58 · 박건준
  /// 함수: parseLoad
  /// 목적: 하중 입력 문자열을 숫자로 바꾼다. 하중을 받아들이는 기준을 한
  ///       곳에 둔다 — 홈 화면 검사(`validate()`)와 저장할 때 변환
  ///       (`MeasurementAssembler.assemble()`)이 둘 다 이 함수를 쓴다. 두
  ///       곳이 따로 판정하면 홈은 통과했는데 측정 뒤 저장이 거절될 수 있다.
  ///       `double.tryParse` 는 "Infinity" · "NaN" 도 숫자로 읽으므로
  ///       유한한지까지 본다.
  /// 인자: text — 하중 입력 문자열. 앞뒤 공백은 지우고 본다
  /// 반환: 0 보다 큰 유한한 하중. 비었거나 그런 수가 아니면 null
  static double? parseLoad(String text) {
    final value = double.tryParse(text.trim()); // 숫자로 읽은 값, 못 읽으면 null
    if (value == null || !value.isFinite || value <= 0) return null;
    return value;
  }

  /// 작성: 2026-10-11 16:58:59 · 박건준
  /// 함수: loadText
  /// 목적: 하중 숫자를 화면 입력칸 · 리포트에 쓸 문자열로 바꾼다. 정수면
  ///       소수점 없이("2000"), 아니면 입력한 자리까지("1.5") 쓴다.
  /// 인자: load — 하중 숫자
  /// 반환: 하중 문자열
  static String loadText(double load) =>
      load == load.truncateToDouble() ? load.toStringAsFixed(0) : '$load';

  /// 작성: 2026-10-04 16:44:32 · 박건준
  /// 수정: 2026-10-27 11:00:00 · 박건준
  /// 함수: toMap
  /// 목적: 기기에 저장할 표로 바꾼다. `SiteInfo.fromMap` 이 되읽는다.
  ///       참고사항은 넣지 않는다 — 현장마다 달라, 남겨 두면 다음 현장
  ///       메일에 섞인다(2026-10-10 사용자 결정). 하중 단위도 넣지
  ///       않는다 — 고를 수 없는 상수(`loadUnit`)다.
  /// 반환: 항목 이름을 열쇠로 하는 표
  Map<String, String> toMap() => <String, String>{
    'jobNo': jobNo,
    'siteName': siteName,
    'bottomFloor': bottomFloor,
    'topFloor': topFloor,
    'direction': direction,
    'model': model,
    'load': load,
    'analysisType': analysisType,
  };

  /// 작성: 2026-10-04 13:31:53 · 박건준
  /// 수정: 2026-12-03 16:00:47 · Codex
  /// 함수: validate
  /// 목적: 측정을 시작해도 되는 현장 정보인지 검사한다. 홈 화면이 측정
  ///       시작 전에, `MeasurementRecorder` 가 저장 전에, 결과 화면이
  ///       재실행 전에 같은 기준으로 부른다 — 기준이 갈라지면 화면은
  ///       통과시켰는데 저장이 거절하는 일이 생긴다.
  ///       필수: 제번 · 현장명 · 층수. 하중 입력란은 2026-12-03 삭제해
  ///       빈 값은 허용한다. 참고사항은 선택이며 기존 숫자 검사는 유지한다.
  /// 반환: 걸린 항목 목록. 문제가 없으면 빈 목록
  List<SiteFieldError> validate() {
    final errors = <SiteFieldError>[]; // 걸린 항목을 모을 목록
    if (jobNo.trim().isEmpty) errors.add(SiteFieldError.jobNoMissing);
    if (siteName.trim().isEmpty) errors.add(SiteFieldError.siteNameMissing);

    // → 로직 이동: parseLoad()
    final loadValue = parseLoad(load); // 0 보다 큰 유한한 하중, 아니면 null
    // 하중 입력란 삭제 후 빈 값은 허용하되, 제공된 값의 오류는 유지한다.
    if (load.trim().isNotEmpty && loadValue == null) {
      errors.add(SiteFieldError.loadNotNumber);
    }

    final bottomText = bottomFloor.trim(); // 앞뒤 공백을 지운 최하층
    final topText = topFloor.trim(); // 앞뒤 공백을 지운 최상층
    if (bottomText.isEmpty || topText.isEmpty) {
      errors.add(SiteFieldError.floorMissing);
      return errors;
    }
    final bottom = parseFloor(bottomText); // 최하층 번호, 층 표기가 아니면 null
    final top = parseFloor(topText); // → 로직 이동: parseFloor()
    if (bottom == null || top == null) {
      errors.add(SiteFieldError.floorNotNumber);
    } else if (bottom >= top) {
      errors.add(SiteFieldError.floorNotAscending);
    }
    return errors;
  }
}
