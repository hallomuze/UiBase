//
//  EvDebugCenterView.swift
//  UiBase / DebugCenter
//
//  개요 · 로그 · 데이터 · 도구 4개 탭으로 된 공용 디버그 화면 (iOS / macOS 공용).
//

import SwiftUI

public struct EvDebugCenterView: View {
    private let config: EvDebugCenterConfig
    private let onClose: (() -> Void)?

    @State private var model = EvDebugCenterModel()
    @State private var selectedTab = Tab.overview
    @Environment(\.dismiss) private var dismiss

    enum Tab: Hashable { case overview, console, data, tools }

    /// - Parameters:
    ///   - config: nil 이면 `EvDebugCenter.configuration()` 을 쓴다.
    ///   - onClose: 닫기 버튼 동작. nil 이면 환경의 dismiss 를 쓴다.
    public init(config: EvDebugCenterConfig? = nil, onClose: (() -> Void)? = nil) {
        self.config = config ?? EvDebugCenter.configuration()
        self.onClose = onClose
    }

    public var body: some View {
        NavigationStack {
            TabView(selection: $selectedTab) {
                EvDebugOverviewTab(config: config)
                    .tabItem { Label("개요", systemImage: "info.circle") }.tag(Tab.overview)
                EvDebugConsoleTab(model: model)
                    .tabItem { Label("로그", systemImage: "text.alignleft") }.tag(Tab.console)
                EvDebugDataTab(model: model, config: config)
                    .tabItem { Label("데이터", systemImage: "cylinder.split.1x2") }.tag(Tab.data)
                EvDebugToolsTab(model: model, config: config) { selectedTab = .console }
                    .tabItem { Label("도구", systemImage: "wrench.adjustable") }.tag(Tab.tools)
            }
            .navigationTitle(config.title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") {
                        if let onClose { onClose() } else { dismiss() }
                    }
                }
            }
        }
        .task {
            // 화면이 떠 있는 동안 0.5초마다 새 로그를 확인한다 (바뀐 경우에만 복사).
            while !Task.isCancelled {
                model.pollLogs()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }
}

// MARK: - 개요

struct EvDebugOverviewTab: View {
    let config: EvDebugCenterConfig
    @State private var summary = ""
    @State private var info: [String: String] = [:]

    var body: some View {
        List {
            EvDebugCustomSections(sections: config.sections, tab: .overview, pinned: true)
            Section("빌드 / 디바이스") {
                Text(summary)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                Button("요약 복사") { EvDebugPlatform.copy(summary) }
            }
            Section("앱 상태") {
                if info.isEmpty {
                    Text("(없음 — config.info 로 추가)").foregroundStyle(.secondary)
                }
                ForEach(info.sorted { left, right in left.key < right.key }, id: \.key) { entry in
                    LabeledContent(entry.key, value: entry.value)
                        .textSelection(.enabled)
                }
            }
            EvDebugCustomSections(sections: config.sections, tab: .overview, pinned: false)
        }
        .onAppear {
            summary = EvDiagnostics.deviceSummary()
            info = config.info()
        }
    }
}

/// 앱이 넣은 섹션을 해당 탭에 그린다. pinned 는 탭 맨 위, 나머지는 공용 섹션 아래.
struct EvDebugCustomSections: View {
    let sections: [EvDebugSection]
    let tab: EvDebugSection.Tab
    let pinned: Bool

    var body: some View {
        ForEach(sections.filter { section in section.tab == tab && section.pinned == pinned }) { section in
            if let highlight = section.highlight {
                Section {
                    section.content()
                        .listRowBackground(highlight.opacity(0.15))
                } header: {
                    Text(section.title)
                        .font(.headline)
                        .foregroundStyle(highlight)
                }
            } else {
                Section(section.title) { section.content() }
            }
        }
    }
}
