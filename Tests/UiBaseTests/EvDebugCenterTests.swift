import XCTest
@testable import UiBase

final class EvDebugCenterTests: XCTestCase {
    override func setUp() {
        super.setUp()
        // 테스트 중에는 파일을 만들지 않는다.
        EvLogBus.shared.writesToFile = false
        EvLogBus.shared.minLevel = .trace
        EvLogBus.shared.clearRing()
    }

    func testEmitAppendsToRingAndBumpsRevision() {
        let before = EvLogBus.shared.revision
        EvLog.info("hello", .network, ["key": "value"])
        let events = EvLogBus.shared.snapshot()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.message, "hello")
        XCTAssertEqual(events.first?.category, .network)
        XCTAssertEqual(events.first?.level, .info)
        XCTAssertNotEqual(EvLogBus.shared.revision, before)
    }

    func testMinLevelDropsLowerLevelsWithoutBuildingMessage() {
        EvLogBus.shared.minLevel = .warning
        var built = false
        EvLog.debug({ built = true; return "skip" }())
        EvLog.error("keep")
        XCTAssertFalse(built, "꺼진 레벨은 메시지 문자열을 만들지 않아야 한다")
        XCTAssertEqual(EvLogBus.shared.snapshot().map(\.message), ["keep"])
    }

    func testHidingOSLogKeepsRingAndDefaultsToVisibleInDebug() {
        #if DEBUG
        XCTAssertFalse(EvLogBus.shared.hidesOSLogMessages, "DEBUG 빌드 기본값은 보임")
        #endif
        EvLogBus.shared.hidesOSLogMessages = true
        defer { EvLogBus.shared.hidesOSLogMessages = false }
        EvLog.info("hidden in oslog")
        XCTAssertEqual(EvLogBus.shared.snapshot().last?.message, "hidden in oslog",
                       "시스템 로그를 가려도 Debug Center 링버퍼에는 그대로 남아야 한다")
    }

    func testRingIsTrimmedToLimit() {
        EvLogBus.shared.ringLimit = 100
        defer { EvLogBus.shared.ringLimit = 4000 }
        for index in 0..<500 { EvLog.trace("line \(index)") }
        let events = EvLogBus.shared.snapshot()
        XCTAssertLessThanOrEqual(events.count, 100 + 200)
        XCTAssertEqual(events.last?.message, "line 499")
    }

    func testCategoryIsExtensibleAndCodableAsPlainString() throws {
        let custom: EvLogCategory = "widget"
        XCTAssertEqual(custom, EvLogCategory("widget"))
        let encoded = try JSONEncoder().encode([custom])
        XCTAssertEqual(String(data: encoded, encoding: .utf8), "[\"widget\"]")
    }

    func testOneLineContainsLevelCategoryAndSortedMeta() {
        let event = EvLogEvent(level: .warning, category: .store, message: "saved",
                               meta: ["zeta": "2", "alpha": "1"], file: "File.swift", line: 12)
        XCTAssertTrue(event.oneLine.contains("[WRN] [store]"))
        XCTAssertTrue(event.oneLine.contains("saved alpha=1 zeta=2"))
        XCTAssertTrue(event.oneLine.contains("File.swift:12"))
    }

    func testFailureRecordsErrorType() {
        struct SampleFailure: Error {}
        EvLog.failure(SampleFailure(), .network, "fetch")
        let event = EvLogBus.shared.snapshot().last
        XCTAssertEqual(event?.level, .error)
        XCTAssertEqual(event?.meta["type"], "SampleFailure")
        XCTAssertTrue(event?.message.hasPrefix("fetch:") ?? false)
    }

    func testClockShiftAndReset() {
        EvClock.shared.reset()
        EvClock.shared.shiftDays(3)
        XCTAssertEqual(EvClock.shared.offsetDays, 3)
        #if DEBUG
        XCTAssertEqual(EvClock.shared.now.timeIntervalSinceNow, 3 * 86_400, accuracy: 5)
        #endif
        EvClock.shared.reset()
        XCTAssertEqual(EvClock.shared.offsetDays, 0)
    }

    func testFeaturesStandardExcludesStoreKit() {
        XCTAssertFalse(EvDebugFeatures.standard.contains(.storeKit))
        XCTAssertTrue(EvDebugFeatures.all.contains(.storeKit))
    }

    func testRawFileViewPrettyPrintsJSON() {
        let url = URL(fileURLWithPath: "/tmp/sample.json")
        let pretty = EvDebugRawFileView.prettyIfJSON("{\"b\":1,\"a\":2}", url: url)
        XCTAssertTrue(pretty.contains("\n"))
        XCTAssertLessThan(pretty.range(of: "\"a\"")!.lowerBound, pretty.range(of: "\"b\"")!.lowerBound)
        XCTAssertEqual(EvDebugRawFileView.prettyIfJSON("plain", url: URL(fileURLWithPath: "/tmp/a.txt")), "plain")
    }
}
