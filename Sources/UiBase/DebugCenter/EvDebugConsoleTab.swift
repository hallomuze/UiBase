//
//  EvDebugConsoleTab.swift
//  UiBase / DebugCenter
//
//  실시간 로그 콘솔: 레벨 필터 · 카테고리 칩 · 검색 · 자동 스크롤 · 일시정지 · 지우기 · 내보내기
//  필터는 "보기"에만 적용된다. 기록 레벨은 도구 탭의 "로그 기록"에서 바꾼다.
//

import SwiftUI

struct EvDebugConsoleTab: View {
    @Bindable var model: EvDebugCenterModel

    var body: some View {
        let visible = model.filteredLogs
        VStack(spacing: 0) {
            Picker("레벨", selection: $model.levelFilter) {
                ForEach(EvLogLevel.allCases) { level in Text(level.tag).tag(level) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 8).padding(.top, 6)

            categoryChips

            TextField("검색 (메시지/카테고리)", text: $model.searchText)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 8)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 3) {
                        ForEach(visible) { event in
                            EvDebugLogRow(event: event).id(event.id)
                        }
                    }
                }
                .onChange(of: model.logs.count) {
                    if model.autoScroll, let last = visible.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            bottomBar(count: visible.count)
        }
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(model.categories, id: \.self) { category in
                    let isOn = !model.hiddenCategories.contains(category)
                    Button(category.rawValue) { model.toggleCategory(category) }
                        .buttonStyle(.plain)
                        .font(.caption2)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(isOn ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.15), in: .capsule)
                        .foregroundStyle(isOn ? Color.accentColor : .secondary)
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
        }
    }

    private func bottomBar(count: Int) -> some View {
        HStack(spacing: 12) {
            Toggle("자동 스크롤", isOn: $model.autoScroll)
                .font(.caption)
                .fixedSize()
            Toggle("일시정지", isOn: $model.isPaused)
                .font(.caption)
                .fixedSize()
            Spacer()
            Text("\(count)줄").font(.caption2).foregroundStyle(.secondary)
            Button("지우기") { model.clearLogs() }.font(.caption)
            Button("내보내기") {
                Task {
                    let header = EvDiagnostics.deviceSummary()
                    if let bundle = await EvLogFileWriter.shared.makeExportBundle(header: header) {
                        EvDebugPlatform.share(bundle)
                    }
                }
            }
            .font(.caption)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Color.evDebugBarBackground)
    }
}

struct EvDebugLogRow: View {
    let event: EvLogEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
                Text(event.level.tag)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 3).padding(.vertical, 1)
                    .background(event.level.color.opacity(0.2), in: .rect(cornerRadius: 3))
                Text(event.category.rawValue).font(.system(size: 9)).foregroundStyle(.tertiary)
                Text(event.date.formatted(date: .omitted, time: .standard))
                    .font(.system(size: 9, design: .monospaced)).foregroundStyle(.tertiary)
                if event.thread != "main" {
                    Text("bg").font(.system(size: 9)).foregroundStyle(.orange)
                }
            }
            Text(event.message)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(event.level.color)
            if !event.meta.isEmpty {
                Text(event.meta.sorted { left, right in left.key < right.key }
                    .map { pair in "\(pair.key)=\(pair.value)" }.joined(separator: " "))
                    .font(.system(size: 9, design: .monospaced)).foregroundStyle(.secondary)
            }
            Text("\(event.file):\(event.line)")
                .font(.system(size: 9)).foregroundStyle(.quaternary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8).padding(.vertical, 2)
        .background(Color.evDebugRowBackground)
        .contextMenu {
            Button("복사") { EvDebugPlatform.copy(event.oneLine) }
            Button("메시지만 복사") { EvDebugPlatform.copy(event.message) }
        }
    }
}
