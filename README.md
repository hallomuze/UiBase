# UiBase

A description of this package.

## EvCalendarView layout metrics

`EvCalendarView` keeps its legacy layout by default. Apps that need a denser or
larger calendar can inject `EvCalendarMetrics` without changing UiBase's device
policy.

```swift
let metrics = EvCalendarMetrics(
    dayCellHeight: calculatedCellWidth,
    usesFixedDayCellHeight: true,
    dayNumberSize: 15,
    dayNumberCircleSize: 26,
    eventTextSize: 11,
    rowSpacing: 4,
    columnSpacing: 4
)

EvCalendarView(
    items: items,
    metrics: metrics,
    onDateTap: { date in
        // Handle selection.
    }
)
```

The default value, `.standard`, preserves the original 64-point day cells and
all existing spacing and font sizes. A tablet app can measure its own calendar
container, divide the available width into seven columns, and pass that width
as `dayCellHeight` to produce square cells.

## Debug Center (iOS / macOS)

앱 개발 중 실기기에서 로그·데이터·알림·시간 등을 확인하고 조작하는 공용 디버그 화면.
`Sources/UiBase/DebugCenter/` 에 있다.

| 탭 | 내용 |
|---|---|
| 개요 | 빌드/기기 요약(복사), 앱이 넘긴 상태 값, 앱 전용 섹션 |
| 로그 | 실시간 콘솔: 레벨 필터, 카테고리 칩, 검색, 자동 스크롤, 일시정지, 지우기, 파일 내보내기 |
| 데이터 | 저장소 용량, 데이터 파일 원문(JSON 들여쓰기), 로그 파일, UserDefaults 키 보기/삭제, 전체 초기화 |
| 도구 | 앱 전용 액션, 시간 조작(EvClock), 로컬 알림, StoreKit, 로그 기록 레벨, 성능/뷰 계층 도구, 메모 |

### 로깅

```swift
EvLog.debug("홈 로드", .ui)
EvLog.warning("저장 실패", .persistence, ["file": name])
EvLog.failure(error, .network, "fetch")

let trace = EvPerfTrace("home.load"); defer { trace.end() }   // 16ms 넘으면 warning

extension EvLogCategory { static let widget: EvLogCategory = "widget" }  // 카테고리 추가
```

- 링버퍼(메모리 4000줄) + OSLog + 파일(2MB 회전, 6개 보관)에 동시에 기록된다.
- 기본 기록 레벨: DEBUG = trace, RELEASE = info. `EvLogBus.shared.minLevel` 로 변경.
- 시스템 로그(OSLog) 내용 가리기: DEBUG = 보임, RELEASE = 가림(`<private>`). `EvLogBus.shared.hidesOSLogMessages` 로 변경. Debug Center 콘솔과 로그 파일에는 영향 없음.
- 기존 `debugLog()` 도 이 버스로 들어가므로 Debug Center 에서 함께 보인다.
- 날짜 로직은 `Date.now` 대신 `EvClock.shared.now` 를 쓰면 Debug Center 에서 날짜를 앞뒤로 옮겨 볼 수 있다.

### 설정과 진입점

```swift
#if DEBUG
EvDebugCenter.configuration = {
    EvDebugCenterConfig { config in
        config.info = { ["isPro": "\(Store.shared.isPro)", "items": "\(Repo.shared.count)"] }
        config.actions = [EvDebugAction("샘플 데이터 넣기") { Repo.shared.seed() }]
        config.sections = [
            EvDebugSection("과금", tab: .overview) { ProOverrideToggle() }
        ]
        config.features = .all
        config.storeKitProductIDs = ["pro.lifetime"]
        config.dataDirectory = myStoreFolder        // 기본: Application Support
    }
}
EvDiagnostics.installCrashHandlers()                // 선택
#endif
```

| 방법 | 코드 |
|---|---|
| 어디서나 열기 | `EvDebugCenter.present()` (iOS: 시트, macOS: 별도 창) |
| SwiftUI 시트 | `.evDebugCenterSheet(isPresented: $show)` |
| 단축키 ⌘⌥D | `.evDebugCenterShortcut()` (Mac, 키보드 달린 iPad, 시뮬레이터) |
| 메뉴 막대 | `.commands { EvDebugCenterCommands() }` |
| iOS 세 손가락 길게 누르기 | `EvDebugCenter.installGesture(on: window)` |
| 화면에 직접 넣기 | `NavigationLink("Debug") { EvDebugCenterView() }` |

진입점은 `#if DEBUG` 안에 두는 것을 권장한다. 뷰 계층 덤프(비공개 API)는 DEBUG 빌드에서만 컴파일된다.
