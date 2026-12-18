import SwiftUI
#if os(macOS)
import AppKit
#endif

/// 편집 / 미리보기
public enum EvMarkdownMode: String, CaseIterable, Identifiable, Sendable {
    case edit, preview

    public var id: String { rawValue }
    public var title: String { self == .edit ? "편집" : "미리보기" }
    public var systemImage: String { self == .edit ? "pencil" : "eye" }
    public var toggled: EvMarkdownMode { self == .edit ? .preview : .edit }
}

/// [✎ 편집 | 👁 미리보기] 스위치. ⇧⌘P 로도 바꾼다 (keyboardShortcut 으로 다른 키를 줄 수 있음).
///
///   ┌──────────────────────┐
///   │ ✎ 편집 │ 👁 미리보기 │
///   └──────────────────────┘
public struct EvMarkdownModePicker: View {
    @Binding private var mode: EvMarkdownMode
    private let shortcut: KeyboardShortcut?

    public init(mode: Binding<EvMarkdownMode>,
                shortcut: KeyboardShortcut? = KeyboardShortcut("p", modifiers: [.command, .shift])) {
        self._mode = mode
        self.shortcut = shortcut
    }

    public var body: some View {
        Picker("보기", selection: $mode) {
            ForEach(EvMarkdownMode.allCases) { m in
                Label(m.title, systemImage: m.systemImage).tag(m)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .help(helpText)
        .background {
            // 화면에는 안 보이는 단축키 버튼
            if let shortcut {
                Button("편집/미리보기 전환") { mode = mode.toggled }
                    .keyboardShortcut(shortcut)
                    .opacity(0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private var helpText: String {
        guard let shortcut else { return "편집 / 미리보기" }
        return "편집 / 미리보기 (\(Self.describe(shortcut)))"
    }

    private static func describe(_ s: KeyboardShortcut) -> String {
        var out = ""
        if s.modifiers.contains(.control) { out += "⌃" }
        if s.modifiers.contains(.option) { out += "⌥" }
        if s.modifiers.contains(.shift) { out += "⇧" }
        if s.modifiers.contains(.command) { out += "⌘" }
        return out + String(s.key.character).uppercased()
    }
}

/// 마크다운 글 편집기: mode 가 .edit 이면 TextEditor, .preview 이면 EvMarkdownView.
/// 미리보기에서 할 일(- [ ])을 누르면 text 원문이 바로 바뀐다.
/// 미리보기 → 편집으로 돌아오면 편집기에 포커스가 간다.
/// 편집 중 목록 줄에서 Enter 를 치면 다음 표시(*, -, 2., - [ ], >)를 자동으로 넣는다 (EvMarkdown.continueList).
public struct EvMarkdownEditor: View {
    @Binding private var text: String
    private let mode: EvMarkdownMode
    private let style: EvMarkdownStyle
    private let autofocus: Bool
    @FocusState private var focused: Bool
    @State private var selection: TextSelection?

    /// - autofocus: 처음 나타날 때 바로 입력할 수 있게 포커스를 줄지
    public init(text: Binding<String>, mode: EvMarkdownMode, style: EvMarkdownStyle = .init(),
                autofocus: Bool = false) {
        self._text = text
        self.mode = mode
        self.style = style
        self.autofocus = autofocus
    }

    public var body: some View {
        Group {
            switch mode {
            case .edit:
                TextEditor(text: $text, selection: $selection)
                    .font(.system(size: style.fontSize))
                    .lineSpacing(style.lineSpacing)
                    .scrollContentBackground(.hidden)
                    .focused($focused)
                    .onChange(of: text) { old, new in
                        // 몇 글자 늘었을 때만 본다 (빠르게 치면 SwiftUI 가 두세 글자를 한 번에 넘긴다).
                        // 커서 위치가 갱신된 뒤에 처리하려고 한 박자 늦춘다
                        // (한글 입력 중 Enter 도 글자가 확정된 다음에 처리된다).
                        guard (1...3).contains(new.count - old.count) else { return }
                        Task { @MainActor in continueListIfNeeded() }
                    }
            case .preview:
                ScrollView {
                    EvMarkdownView(text, style: style) { line in
                        text = EvMarkdown.toggleTask(in: text, line: line)
                    }
                    // TextEditor 안쪽 여백과 맞춰서 모드를 바꿔도 글 위치가 거의 같다
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                }
            }
        }
        .onAppear { if autofocus && mode == .edit { focused = true } }
        .onChange(of: mode) { _, new in if new == .edit { focused = true } }
    }

    /// 커서 바로 앞이 방금 친 줄바꿈이고 앞 줄이 목록이면 다음 표시를 넣는다
    private func continueListIfNeeded() {
        #if os(macOS)
        // macOS: 편집 중인 NSTextView 에 그 부분만 끼워 넣는다.
        // (text 바인딩에 글 전체를 다시 넣으면 커서가 문서 끝으로 가 버린다)
        if let textView = NSApp.keyWindow?.firstResponder as? NSTextView, textView.string == text {
            EvMarkdown.continueList(in: textView)
            return
        }
        #endif
        guard let selection, case .selection(let range) = selection.indices, range.isEmpty,
              range.lowerBound > text.startIndex, range.lowerBound <= text.endIndex else { return }
        let cursor = text.distance(from: text.startIndex, to: range.lowerBound)
        guard let result = EvMarkdown.continueList(text, newlineAt: cursor - 1) else { return }
        text = result.text
        self.selection = TextSelection(insertionPoint: result.text.index(result.text.startIndex,
                                                                         offsetBy: result.cursor))
    }
}
