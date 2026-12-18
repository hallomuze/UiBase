//
//  EvDebugToolsTab.swift
//  UiBase / DebugCenter
//
//  시간 조작 · 알림 · StoreKit · 앱 전용 액션 · 로그 기록 설정 · 성능 도구 · 메모
//

import SwiftUI
import StoreKit
#if canImport(UIKit)
import UIKit
#endif

struct EvDebugToolsTab: View {
    @Bindable var model: EvDebugCenterModel
    let config: EvDebugCenterConfig
    /// 뷰 계층 덤프 후 로그 탭으로 이동
    let showConsole: () -> Void

    var body: some View {
        List {
            EvDebugCustomSections(sections: config.sections, tab: .tools, pinned: true)
            if !config.actions.isEmpty {
                Section("앱 전용 액션") {
                    ForEach(config.actions) { action in
                        Button(action.title, role: action.isDestructive ? .destructive : nil) {
                            EvLog.notice("debug action: \(action.title)", .debugtool)
                            action.run()
                        }
                    }
                }
            }
            EvDebugCustomSections(sections: config.sections, tab: .tools, pinned: false)
            if config.features.contains(.clock) { clockSection }
            if config.features.contains(.notifications) { notificationSection }
            if config.features.contains(.storeKit) { storeKitSection }
            recordingSection
            if config.features.contains(.perfTools) { perfSection }
            if let notes = config.notes {
                Section("메모") {
                    Text(notes)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                }
            }
        }
        .task {
            if config.features.contains(.notifications) { await model.refreshNotifications() }
            if config.features.contains(.storeKit) { await model.refreshStoreKit(productIDs: config.storeKitProductIDs) }
        }
    }

    // MARK: 시간

    private var clockSection: some View {
        Section("시간 조작 (EvClock)") {
            LabeledContent("현재 앱 시각",
                           value: "\(EvClock.shared.now.formatted()) · 오프셋 \(model.clockOffsetDays)일")
            HStack {
                ForEach([(-7, "-7일"), (-1, "-1일"), (1, "+1일"), (7, "+7일"), (30, "+30일"), (365, "+1년")],
                        id: \.0) { days, title in
                    Button(title) { model.shiftClock(days: days) }
                    if days != 365 { Spacer(minLength: 0) }
                }
            }
            .buttonStyle(.bordered)
            .font(.caption)
            Button("리셋") { model.resetClock() }
            Text("앱 코드가 Date.now 대신 EvClock.shared.now 를 써야 적용됩니다. RELEASE 빌드에서는 무시됩니다.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    // MARK: 알림

    private var notificationSection: some View {
        Section("알림") {
            LabeledContent("권한", value: model.notificationStatus)
            LabeledContent("예약 수", value: "\(model.pendingNotifications.count)")
            Button("권한 요청") { Task { await model.requestNotificationPermission() } }
            Button("5초 후 테스트 알림") { Task { await model.scheduleTestNotification() } }
            Button("목록 새로고침") { Task { await model.refreshNotifications() } }
            Button("전체 취소", role: .destructive) { Task { await model.cancelAllNotifications() } }
            ForEach(model.pendingNotifications, id: \.self) { line in
                Text(line).font(.system(size: 10, design: .monospaced))
            }
            Text("앱이 앞에 있을 때는 delegate 설정에 따라 배너가 안 보일 수 있습니다. 홈으로 나가서 확인하세요.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    // MARK: StoreKit

    private var storeKitSection: some View {
        Section("StoreKit") {
            if config.storeKitProductIDs.isEmpty {
                Text("(config.storeKitProductIDs 비어 있음)").foregroundStyle(.secondary)
            }
            ForEach(model.products, id: \.id) { product in
                LabeledContent(product.id, value: product.price).font(.caption)
            }
            LabeledContent("보유", value: model.ownedProducts.isEmpty ? "-" : "\(model.ownedProducts.count)개")
            ForEach(model.ownedProducts, id: \.self) { owned in
                Text(owned).font(.system(size: 10, design: .monospaced))
            }
            if !model.storeKitMessage.isEmpty {
                Text(model.storeKitMessage).font(.caption2).foregroundStyle(.secondary)
            }
            Button("다시 로드") { Task { await model.refreshStoreKit(productIDs: config.storeKitProductIDs) } }
            Button("구매 복원 (AppStore.sync)") {
                Task { await model.restorePurchases(productIDs: config.storeKitProductIDs) }
            }
            #if os(iOS)
            Button("구독 관리 화면") {
                Task {
                    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                    if let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first {
                        try? await AppStore.showManageSubscriptions(in: scene)
                    }
                }
            }
            #endif
        }
    }

    // MARK: 로그 기록

    private var recordingSection: some View {
        Section("로그 기록") {
            Picker("기록 레벨", selection: $model.recordLevel) {
                ForEach(EvLogLevel.allCases) { level in Text(level.tag).tag(level) }
            }
            Toggle("파일에 저장", isOn: $model.writesToFile)
            Text("기록 레벨 미만은 아예 남지 않습니다. 화면에서만 거르려면 로그 탭의 필터를 쓰세요.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    // MARK: 성능

    private var perfSection: some View {
        Section("UI / 성능") {
            Button("현재 화면 계층 덤프") {
                let dump = EvDebugPlatform.viewHierarchyDump()
                EvLog.debug("view hierarchy:\n\(dump.prefix(4000))", .debugtool)
                showConsole()
            }
            Button("의도적 느린 작업 (perf 로그 확인)") {
                Task {
                    let trace = EvPerfTrace("debug.slowWork")
                    try? await Task.sleep(for: .milliseconds(250))
                    trace.end()
                }
            }
            Button("로그 1000줄 폭탄 (링버퍼 테스트)") {
                for index in 0..<1000 { EvLog.trace("flood \(index)", .debugtool) }
            }
            Button("경고/에러/폴트 샘플") {
                EvLog.warning("샘플 경고", .debugtool, ["key": "value"])
                EvLog.error("샘플 에러", .debugtool)
                EvLog.fault("샘플 폴트", .debugtool)
            }
        }
    }
}
