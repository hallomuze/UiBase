//
//  EvDebugDataTab.swift
//  UiBase / DebugCenter
//
//  저장소 용량 · 데이터 파일 원문 · 로그 파일 · UserDefaults · 초기화
//

import SwiftUI

struct EvDebugDataTab: View {
    @Bindable var model: EvDebugCenterModel
    let config: EvDebugCenterConfig

    @State private var confirmWipeData = false
    @State private var confirmWipeDefaults = false

    var body: some View {
        List {
            EvDebugCustomSections(sections: config.sections, tab: .data, pinned: true)
            if config.features.contains(.dataFiles) {
                storageSection
                Section("데이터 파일 (\(model.dataFiles.count))") {
                    if model.dataFiles.isEmpty { Text("(없음)").foregroundStyle(.secondary) }
                    ForEach(model.dataFiles, id: \.self) { fileURL in
                        NavigationLink {
                            EvDebugRawFileView(url: fileURL)
                        } label: {
                            EvDebugFileLabel(url: fileURL)
                        }
                    }
                }
            }

            Section("로그 파일 (\(model.logFiles.count))") {
                ForEach(model.logFiles, id: \.self) { fileURL in
                    NavigationLink {
                        EvDebugRawFileView(url: fileURL)
                    } label: {
                        EvDebugFileLabel(url: fileURL)
                    }
                }
                Button("로그 파일 전부 삭제", role: .destructive) {
                    Task {
                        await EvLogFileWriter.shared.deleteAll()
                        await model.refreshFiles(config: config)
                    }
                }
            }

            if config.features.contains(.userDefaults) {
                defaultsSection
            }

            EvDebugCustomSections(sections: config.sections, tab: .data, pinned: false)

            if config.features.contains(.dataFiles) {
                Section("파괴적 작업") {
                    Button("모든 데이터 삭제 (앱 종료)", role: .destructive) { confirmWipeData = true }
                }
            }
        }
        .task {
            await model.refreshFiles(config: config)
            model.refreshDefaults()
        }
        .refreshable {
            await model.refreshFiles(config: config)
            model.refreshDefaults()
        }
        .alert("정말 모든 데이터를 삭제할까요?", isPresented: $confirmWipeData) {
            Button("삭제", role: .destructive) { wipeData() }
            Button("취소", role: .cancel) {}
        } message: {
            Text("복구할 수 없습니다.")
        }
        .alert("UserDefaults 를 초기화할까요?", isPresented: $confirmWipeDefaults) {
            Button("초기화", role: .destructive) { wipeDefaults() }
            Button("취소", role: .cancel) {}
        }
    }

    private var storageSection: some View {
        Section("저장소") {
            LabeledContent("사용 용량",
                           value: ByteCountFormatter.string(fromByteCount: Int64(model.storageBytes), countStyle: .file))
            Text(config.dataDirectory.path(percentEncoded: false))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Button("경로 복사") { EvDebugPlatform.copy(config.dataDirectory.path(percentEncoded: false)) }
            #if os(macOS)
            Button("Finder에서 열기") { EvDebugPlatform.share(config.dataDirectory) }
            #endif
        }
    }

    private var defaultsSection: some View {
        Section("UserDefaults (\(model.defaultsEntries.count))") {
            ForEach(model.defaultsEntries, id: \.key) { entry in
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.key).font(.caption)
                    Text(entry.value)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
                .contextMenu {
                    Button("값 복사") { EvDebugPlatform.copy(entry.value) }
                    Button("이 키 삭제", role: .destructive) {
                        UserDefaults.standard.removeObject(forKey: entry.key)
                        EvLog.warning("UserDefaults key removed: \(entry.key)", .debugtool)
                        model.refreshDefaults()
                    }
                }
            }
            Button("UserDefaults 초기화", role: .destructive) { confirmWipeDefaults = true }
        }
    }

    private func wipeData() {
        if let custom = config.wipeData {
            EvLog.warning("custom wipeData (debug)", .debugtool)
            custom()
            return
        }
        for fileURL in model.dataFiles { try? FileManager.default.removeItem(at: fileURL) }
        EvLog.warning("ALL DATA FILES WIPED (debug)", .debugtool)
        EvDebugPlatform.terminate()
    }

    private func wipeDefaults() {
        guard let domain = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: domain)
        EvLog.warning("UserDefaults wiped (debug)", .debugtool)
        model.refreshDefaults()
    }
}

struct EvDebugFileLabel: View {
    let url: URL

    var body: some View {
        VStack(alignment: .leading) {
            Text(url.lastPathComponent).font(.caption)
            Text(ByteCountFormatter.string(
                fromByteCount: Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0),
                countStyle: .file))
            .font(.caption2).foregroundStyle(.secondary)
        }
    }
}

/// 로그/JSON 파일 원문 뷰어. 큰 파일은 앞부분만 보여 준다(화면 멈춤 방지).
public struct EvDebugRawFileView: View {
    let url: URL
    @State private var text = "로딩..."

    private static let displayLimit = 400_000

    public init(url: URL) { self.url = url }

    public var body: some View {
        ScrollView {
            Text(text)
                .font(.system(size: 10, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
        }
        .navigationTitle(url.lastPathComponent)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(EvDebugPlatform.shareLabel) { EvDebugPlatform.share(url) }
            }
        }
        .task {
            let fileURL = url
            let limit = Self.displayLimit
            text = await Task.detached(priority: .userInitiated) {
                guard let full = try? String(contentsOf: fileURL, encoding: .utf8) else { return "(읽기 실패)" }
                guard full.count > limit else { return Self.prettyIfJSON(full, url: fileURL) }
                return String(full.prefix(limit)) + "\n\n… (\(full.count - limit)자 생략 — 전체는 공유로 확인)"
            }.value
        }
    }

    /// JSON 이면 보기 좋게 들여쓰기한다.
    nonisolated static func prettyIfJSON(_ raw: String, url: URL) -> String {
        guard url.pathExtension.lowercased() == "json",
              let object = try? JSONSerialization.jsonObject(with: Data(raw.utf8)),
              let pretty = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
              let prettyText = String(data: pretty, encoding: .utf8) else { return raw }
        return prettyText
    }
}
