# UiBase 릴리즈 노트

새 버전을 태그할 때마다 맨 위에 추가한다. 앱에서 버전을 올릴 때 이 문서로 바뀐 점을 확인한다.

## 다음 버전 (미배포 · 브랜치 `feat/debug-center`)

### 추가
- **Debug Center** (iOS / macOS 공용) — `Sources/UiBase/DebugCenter/`
  - 탭 4개: 개요(빌드/기기 요약, 앱 상태) · 로그(실시간 콘솔) · 데이터(파일, UserDefaults, 초기화) · 도구(시간 조작, 알림, StoreKit, 성능)
  - 앱별 내용은 `EvDebugCenterConfig` 로 주입 (상태 값, 전용 버튼, 전용 섹션, 기능 on/off)
  - 여는 방법: `EvDebugCenter.present()`, `.evDebugCenterSheet`, ⌘⌥D 단축키, `EvDebugCenterCommands`, iOS 세 손가락 길게 누르기
- **EvLog 로거**: `EvLog.debug(...)` 등 7단계 레벨, 앱에서 늘릴 수 있는 카테고리, 메모리 링버퍼 + OSLog + 파일(2MB 회전, 6개 보관), `EvPerfTrace`
- `EvClock` (디버그용 시간 이동), `EvDiagnostics` (기기 요약, 크래시 흔적), `EvDebugPaths`

### 변경
- 기존 `debugLog()` / `EvLogger` 기록이 `EvLogBus` 로도 전달되어 Debug Center 로그 탭에 함께 보인다. 콘솔 출력이 `print` 에서 OSLog 로 바뀌었다.

## 0.12.0 — 2026-12-10
- 공용 UI 도우미 추가: `EvRoundedRectShadow`, `EvClearXButton`, `EvBottomBarFadeBackground`, `EvDimmedHintLabel`, `EvAspectFillCrop`, `EvCameraCaptureView`, `EvActivityShareSheet`(`EvShareResult`), `EvMemorySafeImageLoader`, `EvPhotoLibrarySaver`, `EvUncheckedSendableBox`, 이모지 줄바꿈 도우미
- 폴더 정리: `Views/`, `Photo/`, `Utilities/`
- 각 도우미가 푸는 문제를 그림과 함께 문서화

## 0.11.2 — 2026-10-02
- `EvCalendarView`: 달력 로케일 주입 지원

## 0.11.1 — 2026-09-30
- `EvCalendarView`: 레이아웃 크기(`EvCalendarMetrics`) 설정 지원

## 0.11.0 — 2026-08-18
- `EvParticleBurst`, `EvFloatingLabel`: 탭하면 터지는 파티클/점수 효과

## 0.10.2 — 2026-08-17
- `EvAppearanceMode`: 화면 표시용 `titleKey` 추가

## 0.10.1 — 2026-08-17
- `EvButton`: 라벨을 `@ViewBuilder` 로 받도록 변경, 로컬라이제이션 버그 수정

## 0.10.0 — 2026-08-13
- `EvButton`, `EvDebugLogView`, `EvAppearanceModePicker` 추가
- `EvDiskStore`: 저장 위치/날짜 전략 옵션, 백업 슬롯 1개

## 0.9.0 — 2026-08-03
- `EvJSONDocument`, `EvJSONCoder`: JSON 내보내기/가져오기

## 0.8.0 ~ 0.8.3 — 2026-08-03
- `EvCalendarView` 달 높이 조정 시도 후 6주 고정으로 되돌림, 다음 달 날짜 채우기와 달 구분 라벨 제거

## 0.7.0 ~ 0.7.1 — 2026-08-03
- `EvCalendarController.moveToToday()`, 기본 여백 제거, 빈 칸에 다음 달 날짜 흐리게 표시

## 0.6.0 ~ 0.6.1 — 2026-08-03
- `EvCalendarView` 를 연속 월 페이징 달력으로 재작성, SwiftUI 기본 API 로 페이징 안정화

## 0.4.0 ~ 0.4.1 — 2026-08-03
- `EvCalendarView` 스와이프로 달 넘기기, 행 개수 바뀔 때 흔들림 수정

## 0.3.0 — 2026-08-02
- macOS 지원 (UIKit 전용 파일은 조건부 컴파일)

## 0.2.0 — 2026-08-02
- `EvRatingView`, `EvCalendarView` 추가

## 0.1.0 — 2026-08-02
- 첫 버전: Theme, Network, Logger, 저장소 유틸, UIKit 체이닝 도우미
