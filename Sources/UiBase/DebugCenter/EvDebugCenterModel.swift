//
//  EvDebugCenterModel.swift
//  UiBase / DebugCenter
//
//  Debug Center 화면 상태. 로그 폴링, 파일 목록, 알림, StoreKit 정보를 모은다.
//

import Foundation
import Observation
import StoreKit
import UserNotifications

@MainActor @Observable
final class EvDebugCenterModel {
    // 로그 콘솔 (화면 필터일 뿐, 기록 자체에는 영향을 주지 않는다)
    var logs: [EvLogEvent] = []
    var categories: [EvLogCategory] = []
    var levelFilter: EvLogLevel = .trace
    var hiddenCategories: Set<EvLogCategory> = []
    var searchText = ""
    var autoScroll = true
    var isPaused = false
    private var lastRevision = -1

    // 기록 설정 (EvLogBus 에 바로 반영)
    var recordLevel: EvLogLevel = EvLogBus.shared.minLevel {
        didSet { EvLogBus.shared.minLevel = recordLevel }
    }
    var writesToFile: Bool = EvLogBus.shared.writesToFile {
        didSet { EvLogBus.shared.writesToFile = writesToFile }
    }

    // 데이터
    var logFiles: [URL] = []
    var dataFiles: [URL] = []
    var storageBytes = 0
    var defaultsEntries: [(key: String, value: String)] = []

    // 시계
    var clockOffsetDays = EvClock.shared.offsetDays

    // 알림
    var notificationStatus = "-"
    var pendingNotifications: [String] = []

    // StoreKit
    var products: [(id: String, price: String)] = []
    var ownedProducts: [String] = []
    var storeKitMessage = ""

    // MARK: Logs

    var filteredLogs: [EvLogEvent] {
        let query = searchText.lowercased()
        return logs.filter { event in
            event.level >= levelFilter
                && !hiddenCategories.contains(event.category)
                && (query.isEmpty
                    || event.message.lowercased().contains(query)
                    || event.category.rawValue.contains(query))
        }
    }

    /// 링버퍼가 바뀐 경우에만 복사한다.
    func pollLogs() {
        guard !isPaused else { return }
        let bus = EvLogBus.shared
        let revision = bus.revision
        guard revision != lastRevision else { return }
        lastRevision = revision
        logs = bus.snapshot()
        let seen = Set(logs.map(\.category)).union(hiddenCategories)
        if seen.count != categories.count { categories = seen.sorted() }
    }

    func toggleCategory(_ category: EvLogCategory) {
        if hiddenCategories.contains(category) {
            hiddenCategories.remove(category)
        } else {
            hiddenCategories.insert(category)
        }
    }

    func clearLogs() {
        EvLogBus.shared.clearRing()
        logs = []
    }

    // MARK: Files

    func refreshFiles(config: EvDebugCenterConfig) async {
        logFiles = await EvLogFileWriter.shared.files()
        let folder = config.dataDirectory
        let extensions = config.dataFileExtensions
        let (files, bytes) = await Task.detached(priority: .utility) {
            let found = (try? FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
            let filtered = found.filter { fileURL in
                var isFolder: ObjCBool = false
                FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false), isDirectory: &isFolder)
                guard !isFolder.boolValue else { return false }
                return extensions.isEmpty || extensions.contains(fileURL.pathExtension.lowercased())
            }
            .sorted { left, right in left.lastPathComponent < right.lastPathComponent }
            return (filtered, EvDebugPaths.totalSize(of: folder))
        }.value
        dataFiles = files
        storageBytes = bytes
    }

    func refreshDefaults() {
        guard let domain = Bundle.main.bundleIdentifier,
              let values = UserDefaults.standard.persistentDomain(forName: domain) else {
            defaultsEntries = []; return
        }
        defaultsEntries = values
            .map { entry in (key: entry.key, value: String(String(describing: entry.value).prefix(200))) }
            .sorted { left, right in left.key < right.key }
    }

    // MARK: Clock

    func shiftClock(days: Int) {
        EvClock.shared.shiftDays(days)
        clockOffsetDays = EvClock.shared.offsetDays
    }

    func resetClock() {
        EvClock.shared.reset()
        clockOffsetDays = 0
    }

    // MARK: Notifications

    func refreshNotifications() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        notificationStatus = Self.describe(settings.authorizationStatus)
        let requests = await center.pendingNotificationRequests()
        pendingNotifications = requests.map { request in
            let fireDate: Date?
            switch request.trigger {
            case let calendar as UNCalendarNotificationTrigger: fireDate = calendar.nextTriggerDate()
            case let interval as UNTimeIntervalNotificationTrigger: fireDate = interval.nextTriggerDate()
            default: fireDate = nil
            }
            return "\(request.identifier)\n  \(request.content.title) @ \(fireDate?.formatted() ?? "-")"
        }
    }

    func requestNotificationPermission() async {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            EvLog.notice("notification permission granted=\(granted)", .notification)
        } catch {
            EvLog.failure(error, .notification, "requestAuthorization")
        }
        await refreshNotifications()
    }

    func scheduleTestNotification() async {
        let content = UNMutableNotificationContent()
        content.title = "Debug 테스트 알림"
        content.body = "5초 뒤 도착 · \(Date.now.formatted(date: .omitted, time: .standard))"
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "evdebug.test.\(UUID().uuidString.prefix(6))", content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false))
        do {
            try await UNUserNotificationCenter.current().add(request)
            EvLog.notice("test notification scheduled", .notification)
        } catch {
            EvLog.failure(error, .notification, "test notification")
        }
        await refreshNotifications()
    }

    func cancelAllNotifications() async {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        EvLog.warning("all pending notifications removed (debug)", .notification)
        await refreshNotifications()
    }

    private static func describe(_ status: UNAuthorizationStatus) -> String {
        switch status {
        case .notDetermined: return "미결정"
        case .denied: return "거부"
        case .authorized: return "허용"
        case .provisional: return "임시 허용"
        default: return "기타(\(status.rawValue))"
        }
    }

    // MARK: StoreKit

    func refreshStoreKit(productIDs: [String]) async {
        if !productIDs.isEmpty {
            do {
                let loaded = try await Product.products(for: productIDs)
                products = loaded.map { product in (id: product.id, price: product.displayPrice) }
                    .sorted { left, right in left.id < right.id }
            } catch {
                storeKitMessage = "상품 로드 실패: \(error.localizedDescription)"
                EvLog.failure(error, .purchase, "Product.products")
            }
        }
        var owned: [String] = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                let expiry = transaction.expirationDate.map { " ~ \($0.formatted(date: .abbreviated, time: .shortened))" } ?? ""
                owned.append("\(transaction.productID)\(expiry)")
            }
        }
        ownedProducts = owned.sorted()
    }

    func restorePurchases(productIDs: [String]) async {
        do {
            try await AppStore.sync()
            storeKitMessage = "복원 완료"
        } catch {
            storeKitMessage = "복원 실패: \(error.localizedDescription)"
            EvLog.failure(error, .purchase, "AppStore.sync")
        }
        await refreshStoreKit(productIDs: productIDs)
    }
}
