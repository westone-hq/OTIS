# OTIS 단일 운행 기준 변경 및 검증 보고서

검증 기준 커밋: `ab25ffb896459338042bbd9dd9685206c78f58db` (main, v0.0.6).
작업 브랜치: `fix/vcheck-single-trip-report-20261210`.
작성일: 2026-12-10 (한국 시간). 이 보고서는 해당 브랜치의 이 문서를 포함하는 커밋을 대상으로 한다.

## 결론과 전제

요청한 네 변경을 main에서 새로 적용했고, 자동 테스트·실제 PDF 생성·Flutter 화면 렌더링·Android 디버그 빌드를 통과했다. 새 브랜치를 검토·실기 확인할 준비가 됐다. 실제 폰 측정·메일 수신·업데이트 설치 검증까지 끝났다는 의미는 아니다.

측정은 한 번의 연속 운행으로 전제한다. 이전 `fix/moving-peak-segments-20261208`의 운행 구간 분할, 1초 정지 확인, 대체 감지, 신규 품질 경고 코드는 가져오지 않았다. 시작 흔들림을 감지하거나 적분 오차를 보정하는 새 규칙도 없다.

- 기존 브랜치 보관: `cf806ce11d282c8103cb8fb7817331f09c5a2cfa`.
- 기존 `stash@{0}` 보관: `c64be8477722bbb021ee882e567db4dce997143e`. 적용·삭제하지 않았다.
- main 병합, GitHub Actions 수동 실행, 릴리스 생성·게시 없음.
- `590de17`과 기준 `ab25ffb`의 차이는 `admin/설치업체.xlsx`뿐이다.

## 적용 내용과 코드 근거

| 요구 | 적용 | 근거 |
|---|---|---|
| 앱 그래프 순서 | 속도 → 거리 → X → Y → Z → 소음 | `lib/ui/features/result/result_charts.dart`의 `_entries` |
| PDF 차트 쪽 교환 | 2쪽 pos·vel·acc·jerk, 3쪽 X·Y·Z·소음. 운동 주석도 2쪽으로 이동 | `lib/adapter/report/report_chart_page.dart:62`, `:233` |
| 공통 설명 | 앱과 PDF가 `ChartDescription.forAxis()`를 사용. Z는 요청한 ptp·Jptp 설명 그대로 | `lib/domain/report/chart_description.dart`, `lib/adapter/report/report_chart_page.dart:260` |
| Z 범위 | X·Y가 기존에 사용하던 `TravelWindow`를 그대로 전달해 정속·가감속을 판별 | `lib/domain/analysis/measurement_assembler.dart:289`, `:310`, `lib/domain/analysis/motion_zones.dart:193` |
| Jptp 확장 제거 | 새 구간은 `transientPaddingMs: 0`, 정속 앞·뒤를 따로 평가 | `lib/domain/analysis/motion_zones.dart:29`, `:99` |
| acc peak 범위 | 같은 TravelWindow 안의 절댓값 최대. 최대 속도 선택은 종전 전체 시계열 유지 | `lib/domain/report/motion_chart_annotation.dart:84`, `:160` |
| 결과 평균 삭제 | X·Y·Z 평균 3행 삭제. 최대값·거리·속도 여섯 행 표시 | `lib/ui/features/result/result_screen.dart`의 `_metrics` |
| 목록 상태 | X·Y·Z 최대와 소음 최대 네 항목만 사용, 평균 초과 사유 삭제 | `lib/ui/features/history/history_screen.dart:188`, `:218` |

중요: 기존 X·Y 구간은 버튼을 누른 순간부터의 전체 구간이 아니다. 누적 이동량을 기준으로 출발·도착 **각 0.5m를 제외한 기존 TravelWindow**다(`travel_window.dart:61`). 이 판별 함수를 수정하지 않았다. Z는 그 안에서 종전 저역 가속도 문턱·봉우리 비율·최소 정속 길이 규칙을 사용한다. 운행 분할이나 새로운 속도 임계값을 넣지 않았다.

A95 계산·저장·점선은 유지한다. 목록의 정상/초과에만 평균 세 항목을 더 이상 사용하지 않는다. 수치 기준값은 바꾸지 않았다. 기존 종료 여유 계산(`_stopMargin`)도 유지한다. 새 Jptp는 확장하지 않으므로 확장 잘림 플래그는 발생하지 않으며, 과거 저장 플래그와 종료 경고는 유지한다.

과거 결과의 `motionZones`에 새 `transientPaddingMs` 필드가 없으면 당시의 400ms 규칙으로 읽는다. 따라서 과거 저장 최대값과 차트 점의 대응을 보존한다. 새로 분석하는 결과에는 0ms 규칙을 저장한다. 과거 결과를 열었다고 새 기준으로 자동 재분석하지 않는다.

## main 대비 수치 비교 (16종)

단위: 진동 milli-G, 거리 m, 속도 m/s. 화살표는 main → 적용 후다. 소수 표시는 표 가독성을 위한 반올림이며 비교 자체는 원본 정밀도로 수행했다.

모든 16종에서 X·Y·소음 최대, 해당 peak 위치, A95 세 값, total, 최대 속도, TravelWindow, 8개 시계열이 **정확히 같았다**. 아래 판정은 main은 기존 A95 포함 7항목, 적용 후는 요청한 최대 4항목을 사용한다.

| 시나리오 | X / Y / 소음 (양쪽 동일) | Z ptp 전→후 | Jptp 전→후 | total / 최대속도 (동일) | 판정 전→후 |
|---|---|---|---|---|---|
| NORMAL_UP | 0.7 / 0.6 / 55.0 | 7.4 → 7.4 | 44.8 → 39.8 | 10.00 / 1.00 | 정상 → 정상 |
| FAST_15_UP | 0.7 / 0.6 / 55.0 | 7.4 → 7.4 | 44.8 → 39.8 | 10.00 / 1.00 | 정상 → 정상 |
| FAST_STRONG_UP | 41.1 / 0.6 / 55.0 | 7.4 → 7.4 | 44.8 → 39.8 | 10.00 / 1.00 | 초과 → 초과 |
| ONE_FLOOR_UP | 0.7 / 0.6 / 55.0 | 결측 → 결측 | 결측 → 결측 | 3.00 / 1.50 | 초과 → 정상 |
| FIELD_LIKE_UP | 0.7 / 0.7 / 55.0 | 1161.4 → 7.4 | 1201.4 → 39.8 | 22.06 / 1.00 | 초과 → 정상 |
| NORMAL_DOWN | 0.7 / 0.6 / 55.0 | 7.1 → 7.1 | 47.4 → 47.4 | 10.00 / 1.00 | 정상 → 정상 |
| FAST_15_DOWN | 0.7 / 0.6 / 55.0 | 7.1 → 7.1 | 47.4 → 47.4 | 10.00 / 1.00 | 정상 → 정상 |
| FAST_STRONG_DOWN | 41.1 / 0.6 / 55.0 | 7.1 → 7.1 | 47.4 → 47.4 | 10.00 / 1.00 | 초과 → 초과 |
| ONE_FLOOR_DOWN | 0.7 / 0.6 / 55.0 | 결측 → 결측 | 결측 → 결측 | 3.00 / 1.50 | 초과 → 정상 |
| FIELD_LIKE_DOWN | 0.7 / 0.7 / 55.0 | 1161.4 → 7.1 | 1201.4 → 47.2 | 22.05 / 1.00 | 초과 → 정상 |
| NO_NOISE | 0.7 / 0.6 / 결측 | 7.4 → 7.4 | 44.8 → 39.8 | 10.00 / 1.00 | 정상 → 정상 |
| LONG_13_FLOORS | 0.7 / 0.6 / 55.0 | 7.4 → 7.4 | 44.8 → 39.8 | 39.01 / 1.00 | 정상 → 정상 |
| LOW_SPEED | 0.7 / 0.6 / 55.0 | 6.8 → 6.8 | 22.4 → 15.3 | 14.49 / 0.50 | 정상 → 정상 |
| HIGH_SPEED | 0.7 / 0.6 / 55.0 | 14.5 → 14.5 | 129.9 → 121.9 | 39.01 / 3.00 | 정상 → 정상 |
| REFERENCE | 6.6 / 11.1 / 48.7 | 5.5 → 5.5 | 19.1 → 5.1 | 56.84 / 1.74 | 정상 → 정상 |
| DEV_REFERENCE | 3.3 / 3.8 / 63.2 | 7.9 → 7.9 | 9.7 → 4.4 | 8.28 / 1.00 | 정상 → 정상 |

`FAST_15`/`FAST_STRONG`은 기록 시작 1.5초 후 출발한다. 강한 X 진동은 양쪽 모두 **41.1milli-G·초과**, 첫 운행 누락이 없다. 정상 운행에서도 Jptp·acc가 달라질 수 있는데, 기존 0.4초 바깥 후보·측정 구간 밖 후보를 제외한 요청의 결과다. `NORMAL_DOWN`/`FAST_15_DOWN`/`FAST_STRONG_DOWN`은 Z·Jptp·acc도 그대로였다.

`FIELD_LIKE`는 시작부 큰 Z 흔들림 뒤 약 22m를 한 번에 운행하는 합성 데이터다. 소음은 시작·종료 바깥 구간에 95dBA를 넣었다. 시작 흔들림에 의한 이전 Z 최대 약 1161.4가 평가 구간 밖이라 제외되고, X·Y·소음은 그대로였다. 기존 TravelWindow 밖 흔들림이 이 데이터에서 제외됨을 확인한 것이며, 임의의 시작 흔들림·잔류 속도를 모두 교정한다는 뜻은 아니다.

한 층(약 3m) 예시는 기존 정속 최소 길이를 만족하지 않아 Z·Jptp가 양쪽 모두 결측이다. 결측을 0으로 채우거나 새 표시 규칙을 넣지 않았다. 화면·PDF 생성은 정상이며 acc는 기존 X·Y 구간 안에서 표시된다. 합성 사례의 층 입력은 화면 확인용 공통 B2~6 값이므로 행정의 실측 근거로 사용하지 않았다.

한 층 상승·하강의 기존 목록은 A95 초과 때문에 '초과'였다. 적용 후 목록은 평균을 판정에서 제외하므로 '정상'으로 바뀐다. Z 최대 결측 자체는 그대로이며, 목록에 일부 미측정 안내를 유지한다. 이는 최대 네 항목만 쓰도록 요청한 결과이지 판정 기준 수치 변경이 아니다. 원래 캡처 프로브의 `summary.json`은 양쪽 공통 최대 4항목 비교값이므로 실제 목록 판정은 별도 `verdict_validation.json`에서 기존 7항목까지 대조하고 `comparison.csv`에 반영했다.

## Z·Jptp·acc 선택 시각과 pos

각 셀은 main → 적용 후. `값 / 시각s / pos m`이며 acc는 m/s²(부호 유지), 진동은 milli-G다. Jptp에는 제품 라벨상 pos를 붙이지 않지만 점검을 위해 여기에는 같은 선택점의 위치를 적었다. P2P는 두 점이므로 아래는 대표점이며 **두 점 모두 경계 안인지 별도로 검증했다**. 전체 인덱스·경계 포함 여부는 `peaks.csv`에 있다.

| 시나리오 | 지표 | 값 전→후 | 시각 전→후(s) | pos 전→후(m) |
|---|---|---|---|---|
| NORMAL_UP | z | 7.415 → 7.415 | 12.79 → 12.79 | 8.80 → 8.80 |
| NORMAL_UP | jptp | 44.752 → 39.793 | 15.03 → 5.03 | 10.00 → 1.04 |
| NORMAL_UP | acc | -0.547 → -0.527 | 14.96 → 13.06 | 10.00 → 9.07 |
| FAST_15_UP | z | 7.415 → 7.415 | 10.79 → 10.79 | 8.80 → 8.80 |
| FAST_15_UP | jptp | 44.752 → 39.793 | 13.03 → 3.03 | 10.00 → 1.04 |
| FAST_15_UP | acc | -0.547 → -0.527 | 12.96 → 11.06 | 10.00 → 9.07 |
| FAST_STRONG_UP | z | 7.415 → 7.415 | 10.79 → 10.79 | 8.80 → 8.80 |
| FAST_STRONG_UP | jptp | 44.752 → 39.793 | 13.03 → 3.03 | 10.00 → 1.04 |
| FAST_STRONG_UP | acc | -0.547 → -0.527 | 12.96 → 11.06 | 10.00 → 9.07 |
| ONE_FLOOR_UP | z | 결측 → 결측 | 결측 → 결측 | 결측 → 결측 |
| ONE_FLOOR_UP | jptp | 결측 → 결측 | 결측 → 결측 | 결측 → 결측 |
| ONE_FLOOR_UP | acc | -0.841 → -0.841 | 5.05 → 5.05 | 1.59 → 1.59 |
| FIELD_LIKE_UP | z | 1161.425 → 7.400 | 0.63 → 29.79 | 0.04 → 20.85 |
| FIELD_LIKE_UP | jptp | 1201.386 → 39.787 | 0.28 → 10.03 | 0.01 → 1.09 |
| FIELD_LIKE_UP | acc | -3.460 → -0.531 | 0.78 → 30.07 | 0.05 → 21.13 |
| NORMAL_DOWN | z | 7.106 → 7.106 | 12.84 → 12.84 | 1.15 → 1.15 |
| NORMAL_DOWN | jptp | 47.381 → 47.381 | 5.03 → 5.03 | 8.96 → 8.96 |
| NORMAL_DOWN | acc | -0.553 → -0.553 | 4.96 → 4.96 | 9.03 → 9.03 |
| FAST_15_DOWN | z | 7.106 → 7.106 | 10.84 → 10.84 | 1.15 → 1.15 |
| FAST_15_DOWN | jptp | 47.381 → 47.381 | 3.03 → 3.03 | 8.96 → 8.96 |
| FAST_15_DOWN | acc | -0.553 → -0.553 | 2.96 → 2.96 | 9.03 → 9.03 |
| FAST_STRONG_DOWN | z | 7.106 → 7.106 | 10.84 → 10.84 | 1.15 → 1.15 |
| FAST_STRONG_DOWN | jptp | 47.381 → 47.381 | 3.03 → 3.03 | 8.96 → 8.96 |
| FAST_STRONG_DOWN | acc | -0.553 → -0.553 | 2.96 → 2.96 | 9.03 → 9.03 |
| ONE_FLOOR_DOWN | z | 결측 → 결측 | 결측 → 결측 | 결측 → 결측 |
| ONE_FLOOR_DOWN | jptp | 결측 → 결측 | 결측 → 결측 | 결측 → 결측 |
| ONE_FLOOR_DOWN | acc | 0.871 → 0.871 | 5.05 → 5.05 | 1.41 → 1.41 |
| FIELD_LIKE_DOWN | z | 1161.425 → 7.084 | 0.63 → 29.84 | 21.98 → 1.15 |
| FIELD_LIKE_DOWN | jptp | 1201.386 → 47.237 | 0.28 → 10.03 | 21.95 → 20.96 |
| FIELD_LIKE_DOWN | acc | -3.460 → -0.557 | 0.78 → 9.96 | 22.00 → 21.03 |
| NO_NOISE | z | 7.415 → 7.415 | 12.79 → 12.79 | 8.80 → 8.80 |
| NO_NOISE | jptp | 44.752 → 39.793 | 15.03 → 5.03 | 10.00 → 1.04 |
| NO_NOISE | acc | -0.547 → -0.527 | 14.96 → 13.06 | 10.00 → 9.07 |
| LONG_13_FLOORS | z | 7.415 → 7.415 | 41.79 → 41.79 | 37.81 → 37.81 |
| LONG_13_FLOORS | jptp | 44.752 → 39.793 | 44.03 → 5.03 | 39.01 → 1.04 |
| LONG_13_FLOORS | acc | -0.547 → -0.527 | 43.96 → 42.06 | 39.01 → 38.08 |
| LOW_SPEED | z | 6.751 → 6.751 | 31.79 → 31.79 | 13.89 → 13.89 |
| LOW_SPEED | jptp | 22.385 → 15.278 | 34.03 → 5.03 | 14.49 → 0.52 |
| LOW_SPEED | acc | 0.276 → 0.135 | 3.16 → 5.00 | 0.00 → 0.50 |
| HIGH_SPEED | z | 14.499 → 14.499 | 15.79 → 15.79 | 35.40 → 35.40 |
| HIGH_SPEED | jptp | 129.859 → 121.867 | 18.03 → 5.03 | 39.01 → 3.12 |
| HIGH_SPEED | acc | 1.618 → -1.591 | 3.05 → 16.05 | 0.00 → 36.18 |
| REFERENCE | z | 5.534 → 5.534 | 13.81 → 13.81 | 12.66 → 12.66 |
| REFERENCE | jptp | 19.125 → 5.078 | 4.60 → 37.91 | 0.00 → 54.39 |
| REFERENCE | acc | 0.607 → 0.607 | 6.36 → 6.36 | 0.57 → 0.57 |
| DEV_REFERENCE | z | 7.926 → 7.926 | 12.28 → 12.28 | 4.74 → 4.74 |
| DEV_REFERENCE | jptp | 9.683 → 4.364 | 6.12 → 8.40 | 0.00 → 0.91 |
| DEV_REFERENCE | acc | -0.521 → -0.507 | 16.19 → 15.49 | 8.13 → 7.78 |

적용 후 선택점이 있는 모든 사례에서 Z ptp 두 점·Jptp 두 점·acc peak가 같은 X·Y 구간 안에 있었다.

## PDF·화면과 저장 확인

- main 16건＋적용 후 16건＋과거 형식 읽기 2건, 총 34 PDF /102쪽과 그래프·결과 화면 68장을 생성했다.
- 각 PDF는 3쪽이다. 2/3쪽 순서, 여섯 축 공통 설명, peak 라벨과 저장 위치의 대응을 실제 생성 PDF 텍스트와 화면 위젯에서 대조했다.
- 대표 9건의 PDF·앱 전후 비교 이미지를 만들었다. 정상 상승/하강, 1.5초 출발·강한 진동, 시작 흔들림 유형, 기존 기준 데이터에서 순서·라벨·설명을 확인했다. 설명이 축 이름이나 다음 그래프를 덮는 상태는 확인되지 않았다. pos/vel 설명은 빨간 가이드를 지우지 않고 넓은 쪽에 배치한다.
- 결과 화면에는 평균 3행이 없고 최대값·거리·속도가 표시된다. 평균만 초과하는 전용 테스트에서는 목록이 정상이며 평균 사유가 없다.
- PDF 1쪽 그리기 코드·좌표는 변경하지 않았다. 정상 등 7건의 1쪽은 main과 픽셀이 일치했다. FIELD_LIKE 상승/하강 2건은 요청한 Z 최대·위치·판정만 바뀌었다.
- 실제 저장 계층으로 result.json 저장·읽기 후 내용 일치를 확인했다. main 저장 2건을 적용 후 열어 PDF 재생성·그래프를 표시했으며 저장값과 과거 400ms Jptp 점을 유지했다.

## 테스트 결과

| 검증 | 결과 | 증거(외부 evidence 폴더) |
|---|---|---|
| flutter analyze | 지적 0 | analyze_final.log |
| flutter test 전체 | 655 성공, 기본 건너뜀 6 | flutter_test_final.log |
| 명시적 화면·PDF 테스트 | 7 성공 | screenshots.log |
| main/적용 후 생성 검증 | 양쪽 성공, 16 공통 사례＋과거 읽기 2건 | before/summary.json, after/summary.json |
| dart format 읽기 검사 | 180 파일, 변경 0 | 최종 실행 출력 |
| Android debug APK | 성공 | debug_build.log |
| 독립 SciPy Z 재계산 | 기준 2건 일치 | scipy_generated/ |
| 변경 금지 주요 20경로 | 실행 코드 동일(주석 차이 허용) | source_scope.json |
| 보호값 엄밀 비교 | X·Y·noise·A95·total·maxSpeed·위치 시계열 등 일치 | validation.json |

주요 추가/갱신 테스트:

- `single_trip_window_test.dart`: 상승/하강·정상/1.5초 출발, 강한 X 초과, 시작부 Z가 구간 밖, 짧은 운행 결측, 0.4초 바깥 큰 peak 제외, 구간 실패 시 acc 전체 대체 금지, Jptp 두 조각을 잇는 가짜 반주기 금지, 과거 400ms 호환.
- `chart_description_test.dart`: 여섯 축 공통 설명. acc/jerk에는 기존 앱 설명이 없으므로 추가하지 않는다.
- `history_screen_test.dart`: A95만 초과해도 최대 네 지표가 정상이면 정상, 평균 사유 없음.
- `page3_peak_position_test.dart`: 쪽 참조 갱신, 앱/표/3쪽의 동일 위치, 좌우 끝 라벨 경계·A95 회피.
- `report_chart_page_test.dart`·`tune_report_builder_test.dart`·`motion_chart_annotations_test.dart`: 쪽 순서·꼬리말 번호·빨간 가이드·기존 점을 새 쪽에서 대조.

기존 SciPy 정답을 통과시키려고 허용 오차를 늘리지 않았다. 독립 Python/SciPy로 같은 기존 XY 구간·확장 0ms를 재계산하고 정답 JSON은 Jptp만 갱신했다. ride_reference 19.1245247921→5.0776763339, dev_20261006 9.6832002333→4.3642563815. 나머지 정답값은 변경하지 않았다.

## 변경 파일 구분

- 분석: `measurement_assembler.dart`, `motion_zones.dart`, `motion_chart_annotation.dart`.
- 공통 설명·PDF: 새 `chart_description.dart`, `report_chart_page.dart`, `report_chart_page_layout.dart`, `docs/report_layout.json`. 기존 좌표를 유지하고 설명용 위치·크기만 추가해 정본 MD5를 갱신했다.
- 앱: `result_charts.dart`, `result_screen.dart`, `history_screen.dart`.
- 쪽 참조·의미를 따라가는 주석만: `report_chart_renderer.dart`, `device_response.dart`, `kinematics.dart`, `ride_weighting.dart`, `capture_config.dart`, `measurement_result.dart`, `chart_axes.dart`, `chart_peak_annotation.dart`, `chart_position_label.dart`, `motion_annotation_layout.dart`, `report_layout.dart`.
- 사양: `docs/spec/report.md`, `docs/spec/signal_processing.md`.
- 테스트/독립 정답 생성: 새 단일 운행 입력·회귀 테스트, 기존 page2 테스트를 page3으로 변경, 기존 표시/쪽 테스트와 SciPy Jptp 정답·생성기를 갱신했다.
- 워크플로·공개 버전·명단·서명 설정·계산 기준값·파일명/메일 코드·PDF 1쪽 코드는 변경하지 않았다.

## 한계와 실기 확인

요청한 정확한 `RAW_2026F_1208_20261208-084126` 원본은 찾지 못했고, Downloads의 같은 이름 REPORT PDF만으로는 입력 전체를 복원할 수 없다. 이번에는 같은 유형의 시작 Z 흔들림＋단일 운행 합성과 기존 기준 기록으로 검증했다. 12/8 원본 자체의 재분석 완료로 주장하지 않는다.

중간 정지는 이번 전제 밖이다. XY 판별은 기존 누적 이동량의 연속 구간이므로 중간 정지를 자동 제외하지 않는다. 시작 흔들림으로 적분 자체가 치우치는 경우도 이번에 보정하지 않는다. 짧은 운행의 정속 부족 Z 결측, 도착 직후 종료의 기존 위험, 매우 좁은 화면·큰 글씨의 기존 라벨 배치를 모두 해결하는 변경은 아니다.

Android 빌드는 성공했다. 현재 Kotlin 플러그인 방식에 대한 Flutter의 향후 이전 경고가 있지만 이번 빌드 실패는 아니다. 빌드 도구 설정은 변경하지 않았다.

실제 폰으로 아래를 확인한다:

- [ ] 중간 정지 없는 상승·하강 한 번씩. 입력/저장/결과/순서 확인.
- [ ] 기록 시작 후·도착 후 충분히 기다리고 폰에 손대지 않고 측정.
- [ ] 한 층 짧은 운행에서 Z 결측을 0으로 오인하지 않음. 결측이어도 화면·PDF가 열림.
- [ ] 약 1.5초 빠른 출발에서 첫 운행 표시와 실제 초과 확인.
- [ ] 같은 새 기록의 앱·PDF 1/3쪽 ptp/pos와 2쪽 acc 가이드 대조.
- [ ] 기존 0.0.4/0.0.5 기록의 그래프·PDF 재생성·메일 첨부 확인.
- [ ] 기존 앱 위 업데이트 설치 시 설정·기록 보존. 수신 측에서 메일 PDF 열기.

## 로컬 증거 자료

`D:/OTIS-Validation/20261210_single_trip/evidence/`

- `comparison.csv`: main/적용 후 32행, 전체 최대값·거리·속도·구간·판정.
- `peaks.csv`: 전체 축 182행, 시각·위치·P2P 두 인덱스·구간 포함 여부.
- `validation.json`, `source_scope.json`, `pdf_validation.json`, `page1_pixel_comparison.json`, `changed_metrics.json`, `verdict_validation.json`.
- `after/NORMAL_UP.pdf`, `after/NORMAL_DOWN.pdf`, `after/FAST_STRONG_UP.pdf`, `after/FIELD_LIKE_UP.pdf`.
- `review/*_pdf_comparison.png`, `review/*_app_comparison.png`: 전후 비교.
- `before/`, `after/`: 각 JSON·PDF·실제 Flutter 결과/그래프 화면.
- debug APK: 작업 트리의 `build/app/outputs/flutter-apk/app-debug.apk`.

이 보고서와 사양·소스·테스트를 새 브랜치에 저장한다. 대용량 생성물·검증 환경은 Git에 추가하지 않는다.
