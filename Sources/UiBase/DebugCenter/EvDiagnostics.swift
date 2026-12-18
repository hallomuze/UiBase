//
//  EvDiagnostics.swift
//  UiBase / DebugCenter
//
//  기기/빌드 요약, 개발용 크래시 흔적 기록, 디버그용 경로 도우미, 타임머신 시계.
//

import Foundation
import OSLog
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Paths

public enum EvDebugPaths {
    /// 앱 전용 Application Support 폴더.
    /// macOS(샌드박스 미사용)에서는 다른 앱과 겹치지 않도록 번들 ID 하위 폴더를 쓴다.
    public static var appSupport: URL {
        var folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        #if os(macOS)
        folder.appendPathComponent(Bundle.main.bundleIdentifier ?? "UiBase", isDirectory: true)
        #endif
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// EvLogFileWriter 저장 위치
    public static var logs: URL { appSupport.appendingPathComponent("EvLogs", isDirectory: true) }

    /// 폴더 전체 크기(byte). 하위 폴더 포함.
    public static func totalSize(of folder: URL) -> Int {
        guard let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        var total = 0
        for case let fileURL as URL in enumerator {
            total += (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        }
        return total
    }
}

// MARK: - Diagnostics

public enum EvDiagnostics {
    /// 로그 내보내기·버그 리포트 머리말용 한 덩어리 요약
    @MainActor
    public static func deviceSummary() -> String {
        let bundle = Bundle.main
        let process = ProcessInfo.processInfo
        let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = bundle.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        #if os(iOS)
        let osName = "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        #else
        let osName = "macOS \(process.operatingSystemVersionString)"
        #endif
        #if DEBUG
        let config = "DEBUG"
        #else
        let config = "RELEASE"
        #endif
        return """
        app=\(bundle.infoDictionary?["CFBundleName"] as? String ?? "?")  bundle=\(bundle.bundleIdentifier ?? "?") v\(version)(\(build)) \(config)
        os=\(osName)  model=\(machineModel())
        locale=\(Locale.current.identifier)  tz=\(TimeZone.current.identifier)
        thermal=\(process.thermalState.rawValue)  lowPower=\(process.isLowPowerModeEnabled)  debugger=\(isDebuggerAttached)
        """
    }

    /// 예: iPhone17,1 / Mac15,6 (시뮬레이터는 흉내 내는 기기 모델)
    public static func machineModel() -> String {
        if let sim = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return "\(sim) (sim)" }
        #if os(macOS)
        let key = "hw.model"
        #else
        let key = "hw.machine"
        #endif
        var size = 0
        sysctlbyname(key, nil, &size, nil, 0)
        guard size > 0 else { return "?" }
        var buffer = [CChar](repeating: 0, count: size)
        sysctlbyname(key, &buffer, &size, nil, 0)
        return String(cString: buffer)
    }

    /// Xcode 디버거가 붙어 있는지
    public static var isDebuggerAttached: Bool {
        var info = kinfo_proc()
        var query: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        var size = MemoryLayout<kinfo_proc>.stride
        guard sysctl(&query, UInt32(query.count), &info, &size, nil, 0) == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }

    /// 크래시 흔적을 OSLog/링버퍼에 남긴다. 정식 크래시 리포터 대체가 아니라 개발용 보조.
    /// 앱 시작 시 한 번 호출. (다른 크래시 리포터 SDK 와 같이 쓰면 핸들러가 덮어써질 수 있다.)
    public static func installCrashHandlers() {
        NSSetUncaughtExceptionHandler { exception in
            EvLogBus.shared.emit(.fault, .lifecycle,
                                 "UNCAUGHT \(exception.name.rawValue): \(exception.reason ?? "-")",
                                 meta: ["stack": exception.callStackSymbols.prefix(20).joined(separator: " | ")])
        }
        for signalNumber in [SIGABRT, SIGILL, SIGSEGV, SIGFPE, SIGBUS, SIGTRAP] {
            signal(signalNumber) { received in
                EvLogBus.shared.emit(.fault, .lifecycle, "SIGNAL \(received)")
                signal(received, SIG_DFL); raise(received)
            }
        }
    }
}

// MARK: - Clock

/// 디버그용 타임머신 시계. 알림/스트릭/D-Day/유통기한 같은 날짜 로직을
/// 실기기에서 "며칠 뒤"로 넘겨 확인할 때 쓴다.
///
/// 앱 코드에서 `Date.now` 대신 `EvClock.shared.now` 를 써야 효과가 있다.
/// RELEASE 빌드에서는 오프셋이 무시되고 항상 실제 시각을 돌려준다.
public final class EvClock: Sendable {
    public static let shared = EvClock()
    private let offsetLock = OSAllocatedUnfairLock(initialState: TimeInterval(0))
    private init() {}

    /// 디버그 전용 시간 오프셋(초)
    public var debugOffset: TimeInterval {
        get { offsetLock.withLock { $0 } }
        set {
            offsetLock.withLock { $0 = newValue }
            EvLog.notice("clock offset -> \(Int(newValue / 86_400))d", .debugtool)
        }
    }

    public var offsetDays: Int { Int(debugOffset / 86_400) }

    public var now: Date {
        #if DEBUG
        Date.now.addingTimeInterval(debugOffset)
        #else
        Date.now
        #endif
    }

    public var today: Date { Calendar.current.startOfDay(for: now) }
    public func shiftDays(_ days: Int) { debugOffset += Double(days) * 86_400 }
    public func shift(seconds: TimeInterval) { debugOffset += seconds }
    public func reset() { debugOffset = 0 }
}
