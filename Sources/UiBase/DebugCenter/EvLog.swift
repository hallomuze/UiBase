//
//  EvLog.swift
//  UiBase / DebugCenter
//
//  레벨 · 카테고리 · 링버퍼 · OSLog · 파일 저장까지 한 번에 하는 공용 로거.
//  Debug Center 의 "로그" 탭이 이 버스의 링버퍼를 그대로 보여 준다.
//
//    EvLog.debug("홈 로드", .ui)
//    EvLog.warning("저장 실패", .persistence, ["file": name])
//    EvLog.failure(error, .network, "fetch")
//
//  카테고리는 문자열 기반이라 앱에서 자유롭게 늘릴 수 있다.
//    extension EvLogCategory { static let widget: EvLogCategory = "widget" }
//
//  iOS / macOS 공용.
//

import Foundation
import OSLog
import SwiftUI

// MARK: - Level

public enum EvLogLevel: Int, Sendable, Comparable, CaseIterable, Codable, Identifiable {
    case trace = 0, debug, info, notice, warning, error, fault

    public var id: Int { rawValue }

    public static func < (left: EvLogLevel, right: EvLogLevel) -> Bool { left.rawValue < right.rawValue }

    public var tag: String {
        switch self {
        case .trace:   return "TRC"
        case .debug:   return "DBG"
        case .info:    return "INF"
        case .notice:  return "NOT"
        case .warning: return "WRN"
        case .error:   return "ERR"
        case .fault:   return "FLT"
        }
    }

    public var emoji: String {
        switch self {
        case .trace:   return "·"
        case .debug:   return "•"
        case .info:    return "i"
        case .notice:  return "!"
        case .warning: return "▲"
        case .error:   return "✕"
        case .fault:   return "☠"
        }
    }

    /// 콘솔 화면에서 쓰는 색 (iOS/macOS 공용 SwiftUI Color)
    public var color: Color {
        switch self {
        case .trace:   return .secondary.opacity(0.6)
        case .debug:   return .secondary
        case .info:    return .primary
        case .notice:  return .teal
        case .warning: return .orange
        case .error:   return .red
        case .fault:   return .purple
        }
    }

    var osType: OSLogType {
        switch self {
        case .trace, .debug:     return .debug
        case .info:              return .info
        case .notice, .warning:  return .default
        case .error:             return .error
        case .fault:             return .fault
        }
    }
}

// MARK: - Category

/// 로그 카테고리. 문자열 기반이라 앱마다 자유롭게 추가할 수 있다.
/// 이미 쓰고 있는 이름은 바꾸지 말 것 (과거 로그 파일 grep 호환).
public struct EvLogCategory: RawRepresentable, Hashable, Comparable, Sendable, Codable, ExpressibleByStringLiteral {
    public let rawValue: String

    public init(rawValue: String) { self.rawValue = rawValue }
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }

    public static func < (left: EvLogCategory, right: EvLogCategory) -> Bool { left.rawValue < right.rawValue }

    public static let app: EvLogCategory = "app"
    public static let ui: EvLogCategory = "ui"
    public static let store: EvLogCategory = "store"
    public static let persistence: EvLogCategory = "persistence"
    public static let migration: EvLogCategory = "migration"
    public static let network: EvLogCategory = "network"
    public static let purchase: EvLogCategory = "purchase"
    public static let notification: EvLogCategory = "notification"
    public static let perf: EvLogCategory = "perf"
    public static let debugtool: EvLogCategory = "debugtool"
    public static let lifecycle: EvLogCategory = "lifecycle"
}

// MARK: - Event

public struct EvLogEvent: Sendable, Identifiable, Codable {
    public let id: UUID
    public let date: Date
    public let level: EvLogLevel
    public let category: EvLogCategory
    public let message: String
    public let meta: [String: String]
    public let file: String
    public let function: String
    public let line: Int
    /// "main" 또는 "bg"
    public let thread: String

    public init(id: UUID = UUID(), date: Date = .now, level: EvLogLevel, category: EvLogCategory,
                message: String, meta: [String: String] = [:],
                file: String = "", function: String = "", line: Int = 0, thread: String = "main") {
        self.id = id; self.date = date; self.level = level; self.category = category
        self.message = message; self.meta = meta
        self.file = file; self.function = function; self.line = line; self.thread = thread
    }

    static let timestampStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true, timeZone: .current)

    /// 파일 저장/복사용 한 줄 표현
    public var oneLine: String {
        let timestamp = date.formatted(Self.timestampStyle)
        let metaText = meta.isEmpty ? "" : " " + meta.sorted { $0.key < $1.key }
            .map { pair in "\(pair.key)=\(pair.value)" }.joined(separator: " ")
        return "\(timestamp) [\(level.tag)] [\(category.rawValue)] [\(thread)] \(message)\(metaText) — \(file):\(line) \(function)"
    }
}

// MARK: - Bus

/// 락 기반 로그 버스. 어느 스레드/actor 에서든 바로 emit 할 수 있다.
/// - 링버퍼(메모리): Debug Center 콘솔이 읽는다.
/// - OSLog: Xcode 콘솔 / Console.app 에 보인다.
/// - 파일: `EvLogFileWriter` 가 크기 기반으로 회전하며 저장한다.
public final class EvLogBus: Sendable {
    public static let shared = EvLogBus()

    private struct State {
        var minLevel: EvLogLevel
        var writesToFile = true
        var writesToOSLog = true
        var hidesOSLogMessages: Bool
        var ring: [EvLogEvent] = []
        var ringLimit = 4000
        /// 링버퍼가 바뀔 때마다 증가. 콘솔이 변경 여부만 싸게 확인할 수 있게.
        var revision = 0
    }

    private let state: OSAllocatedUnfairLock<State>
    private let continuation: AsyncStream<EvLogEvent>.Continuation
    private let loggers = OSAllocatedUnfairLock(initialState: [EvLogCategory: Logger]())
    private let subsystem: String

    private init() {
        #if DEBUG
        let initial = EvLogLevel.trace
        #else
        let initial = EvLogLevel.info
        #endif
        #if DEBUG
        let hides = false
        #else
        let hides = true
        #endif
        state = OSAllocatedUnfairLock(initialState: State(minLevel: initial, hidesOSLogMessages: hides))
        subsystem = Bundle.main.bundleIdentifier ?? "UiBase"
        let (stream, streamContinuation) = AsyncStream.makeStream(of: EvLogEvent.self, bufferingPolicy: .bufferingNewest(2000))
        continuation = streamContinuation
        Task.detached(priority: .utility) {
            await EvLogFileWriter.shared.consume(stream)
        }
    }

    /// 이 레벨 미만은 기록하지 않는다. 기본값: DEBUG = trace, RELEASE = info
    public var minLevel: EvLogLevel {
        get { state.withLock { $0.minLevel } }
        set { state.withLock { $0.minLevel = newValue } }
    }

    /// 파일 저장 여부 (기본 true)
    public var writesToFile: Bool {
        get { state.withLock { $0.writesToFile } }
        set { state.withLock { $0.writesToFile = newValue } }
    }

    /// OSLog(Xcode 콘솔) 출력 여부 (기본 true).
    /// 앱에 이미 자체 로거가 있고 그 로그를 이 버스로 넘겨 Debug Center 에서만 보려면 false 로 둔다.
    public var writesToOSLog: Bool {
        get { state.withLock { $0.writesToOSLog } }
        set { state.withLock { $0.writesToOSLog = newValue } }
    }

    /// OSLog(시스템 로그)에 메시지 내용을 가릴지. 기본값: DEBUG = 보임, RELEASE = 가림.
    /// 가리면 Console.app·sysdiagnose 에서 메시지가 `<private>` 로 보인다 (기기에 Xcode 를 붙인 개발 중에는 보일 수 있음).
    /// Debug Center 링버퍼와 로그 파일(앱 샌드박스 안)에는 영향이 없다.
    /// 민감한 내용을 다루는 앱이 아니라서 출시 빌드에서도 시스템 로그로 원인을 보고 싶다면 false 로 둔다.
    public var hidesOSLogMessages: Bool {
        get { state.withLock { $0.hidesOSLogMessages } }
        set { state.withLock { $0.hidesOSLogMessages = newValue } }
    }

    /// 메모리에 들고 있는 최근 로그 개수 (기본 4000)
    public var ringLimit: Int {
        get { state.withLock { $0.ringLimit } }
        set { state.withLock { $0.ringLimit = max(100, newValue) } }
    }

    public var revision: Int { state.withLock { $0.revision } }

    public func accepts(_ level: EvLogLevel) -> Bool {
        state.withLock { level >= $0.minLevel }
    }

    public func snapshot() -> [EvLogEvent] { state.withLock { $0.ring } }

    public func clearRing() {
        state.withLock { $0.ring.removeAll(); $0.revision &+= 1 }
    }

    private func logger(for category: EvLogCategory) -> Logger {
        loggers.withLock { cache in
            if let cached = cache[category] { return cached }
            let created = Logger(subsystem: subsystem, category: category.rawValue)
            cache[category] = created
            return created
        }
    }

    public func emit(_ level: EvLogLevel, _ category: EvLogCategory, _ message: String,
                     meta: [String: String] = [:],
                     file: String = #fileID, function: String = #function, line: Int = #line) {
        guard accepts(level) else { return }

        let event = EvLogEvent(level: level, category: category, message: message, meta: meta,
                           file: (file as NSString).lastPathComponent,
                           function: function, line: line,
                           thread: Thread.isMainThread ? "main" : "bg")

        let (toFile, toOSLog, hidesMessage): (Bool, Bool, Bool) = state.withLock { current in
            current.ring.append(event)
            // 매번 removeFirst 하지 않고 여유분이 찼을 때 한 번에 잘라낸다.
            if current.ring.count > current.ringLimit + 200 {
                current.ring.removeFirst(current.ring.count - current.ringLimit)
            }
            current.revision &+= 1
            return (current.writesToFile, current.writesToOSLog, current.hidesOSLogMessages)
        }
        if toOSLog {
            // privacy 는 컴파일 시점 값이어야 해서 두 갈래로 쓴다.
            if hidesMessage {
                logger(for: category).log(level: level.osType, "\(level.emoji) \(message, privacy: .private)")
            } else {
                logger(for: category).log(level: level.osType, "\(level.emoji) \(message, privacy: .public)")
            }
        }
        if toFile { continuation.yield(event) }
    }
}

// MARK: - Entry points

/// 호출부: `EvLog.debug("message", .ui)`
public enum EvLog {
    @inlinable public static func trace(_ message: @autoclosure () -> String, _ category: EvLogCategory = .app,
                                    _ meta: [String: String] = [:],
                                    file: String = #fileID, function: String = #function, line: Int = #line) {
        send(.trace, message, category, meta, file, function, line)
    }
    @inlinable public static func debug(_ message: @autoclosure () -> String, _ category: EvLogCategory = .app,
                                    _ meta: [String: String] = [:],
                                    file: String = #fileID, function: String = #function, line: Int = #line) {
        send(.debug, message, category, meta, file, function, line)
    }
    @inlinable public static func info(_ message: @autoclosure () -> String, _ category: EvLogCategory = .app,
                                    _ meta: [String: String] = [:],
                                    file: String = #fileID, function: String = #function, line: Int = #line) {
        send(.info, message, category, meta, file, function, line)
    }
    @inlinable public static func notice(_ message: @autoclosure () -> String, _ category: EvLogCategory = .app,
                                    _ meta: [String: String] = [:],
                                    file: String = #fileID, function: String = #function, line: Int = #line) {
        send(.notice, message, category, meta, file, function, line)
    }
    @inlinable public static func warning(_ message: @autoclosure () -> String, _ category: EvLogCategory = .app,
                                    _ meta: [String: String] = [:],
                                    file: String = #fileID, function: String = #function, line: Int = #line) {
        send(.warning, message, category, meta, file, function, line)
    }
    @inlinable public static func error(_ message: @autoclosure () -> String, _ category: EvLogCategory = .app,
                                    _ meta: [String: String] = [:],
                                    file: String = #fileID, function: String = #function, line: Int = #line) {
        send(.error, message, category, meta, file, function, line)
    }
    @inlinable public static func fault(_ message: @autoclosure () -> String, _ category: EvLogCategory = .app,
                                    _ meta: [String: String] = [:],
                                    file: String = #fileID, function: String = #function, line: Int = #line) {
        send(.fault, message, category, meta, file, function, line)
    }

    /// Error 를 타입 이름과 함께 error 레벨로 기록
    public static func failure(_ failure: Error, _ category: EvLogCategory = .app, _ context: String = "",
                               file: String = #fileID, function: String = #function, line: Int = #line) {
        EvLogBus.shared.emit(.error, category, "\(context.isEmpty ? "error" : context): \(failure)",
                             meta: ["type": String(describing: type(of: failure))],
                             file: file, function: function, line: line)
    }

    /// 레벨이 꺼져 있으면 메시지 문자열을 만들지도 않는다.
    @usableFromInline
    static func send(_ level: EvLogLevel, _ message: () -> String, _ category: EvLogCategory, _ meta: [String: String],
                     _ file: String, _ function: String, _ line: Int) {
        let bus = EvLogBus.shared
        guard bus.accepts(level) else { return }
        bus.emit(level, category, message(), meta: meta, file: file, function: function, line: line)
    }
}

// MARK: - Perf

/// 성능 계측. signpost(Instruments) + 로그 동시 기록.
///
///     let trace = EvPerfTrace("home.load"); defer { trace.end() }
///
/// threshold 를 넘으면 warning, 아니면 debug 레벨로 남는다.
public struct EvPerfTrace: Sendable {
    private let name: StaticString
    private let start: ContinuousClock.Instant
    private let signposter: OSSignposter
    private let interval: OSSignpostIntervalState

    public init(_ name: StaticString) {
        let poster = OSSignposter(subsystem: Bundle.main.bundleIdentifier ?? "UiBase", category: "perf")
        self.name = name
        self.signposter = poster
        self.interval = poster.beginInterval(name, id: poster.makeSignpostID())
        self.start = ContinuousClock.now
    }

    public func end(_ threshold: Duration = .milliseconds(16)) {
        let elapsed = ContinuousClock.now - start
        signposter.endInterval(name, interval)
        let millis = Double(elapsed.components.seconds) * 1000 + Double(elapsed.components.attoseconds) / 1e15
        EvLogBus.shared.emit(elapsed > threshold ? .warning : .debug, .perf,
                             "\(name) \(String(format: "%.2f", millis))ms")
    }
}
