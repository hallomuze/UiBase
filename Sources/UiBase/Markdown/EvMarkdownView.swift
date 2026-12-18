import SwiftUI

/// 미리보기 글자 모양. 앱의 글자 크기 설정에 맞춰 fontSize 만 바꿔 넘기면 된다.
public struct EvMarkdownStyle {
    public var fontSize: CGFloat
    public var lineSpacing: CGFloat
    public var blockSpacing: CGFloat
    /// 목록 점, 인용 막대, 체크 표시 색
    public var accent: Color

    public init(fontSize: CGFloat = 15, lineSpacing: CGFloat = 4, blockSpacing: CGFloat = 10,
                accent: Color = .accentColor) {
        self.fontSize = fontSize
        self.lineSpacing = lineSpacing
        self.blockSpacing = blockSpacing
        self.accent = accent
    }
}

/// 마크다운 미리보기 (읽기 전용, 글자 선택 가능).
/// onToggleTask 를 주면 "- [ ]" 할 일을 눌러서 체크할 수 있다 (몇 번째 줄인지 넘어온다).
///
///   EvMarkdownView(text) { line in text = EvMarkdown.toggleTask(in: text, line: line) }
public struct EvMarkdownView: View {
    private let blocks: [EvMarkdownBlock]
    private let style: EvMarkdownStyle
    private let onToggleTask: ((Int) -> Void)?

    public init(_ text: String, style: EvMarkdownStyle = .init(), onToggleTask: ((Int) -> Void)? = nil) {
        self.blocks = EvMarkdown.parse(text)
        self.style = style
        self.onToggleTask = onToggleTask
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: style.blockSpacing) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                view(for: block, isFirst: index == 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .font(.system(size: style.fontSize))
        .lineSpacing(style.lineSpacing)
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func view(for block: EvMarkdownBlock, isFirst: Bool) -> some View {
        switch block {
        case .heading(let level, let text):
            VStack(alignment: .leading, spacing: 6) {
                Text(inline(text))
                    .font(.system(size: style.fontSize * Self.headingScale(level),
                                  weight: level <= 2 ? .bold : .semibold))
                if level == 1 { Divider() }
            }
            .padding(.top, isFirst ? 0 : (level <= 2 ? 8 : 4))

        case .paragraph(let text):
            Text(inline(text))
                .fixedSize(horizontal: false, vertical: true)

        case .bullet(let indent, let text):
            item(indent: indent, text: text) {
                Text(indent.isMultiple(of: 2) ? "•" : "◦")
                    .fontWeight(.bold)
                    .foregroundStyle(style.accent)
            }

        case .numbered(let indent, let number, let text):
            item(indent: indent, text: text) {
                Text("\(number).").monospacedDigit().foregroundStyle(.secondary)
            }

        case .task(let indent, let checked, let text, let line):
            item(indent: indent, text: text, done: checked) {
                Button {
                    onToggleTask?(line)
                } label: {
                    Image(systemName: checked ? "checkmark.square.fill" : "square")
                        .foregroundStyle(checked ? style.accent : .secondary)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(onToggleTask == nil)
            }

        case .quote(let text):
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(style.accent.opacity(0.55))
                    .frame(width: 3)
                Text(inline(text))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .fixedSize(horizontal: false, vertical: true)

        case .code(let language, let code):
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code.isEmpty ? " " : code)
                    .font(.system(size: style.fontSize * 0.88, design: .monospaced))
                    .lineSpacing(2)
                    .padding(12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.06)))
            .overlay(alignment: .topTrailing) {
                if !language.isEmpty {
                    Text(language)
                        .font(.system(size: style.fontSize * 0.7, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .padding(6)
                }
            }

        case .rule:
            Divider().padding(.vertical, 4)
        }
    }

    /// 목록 한 줄: [표시] 내용. 표시 칸 너비를 맞춰서 여러 줄이어도 글이 가지런하다.
    private func item<Marker: View>(indent: Int, text: String, done: Bool = false,
                                    @ViewBuilder marker: () -> Marker) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            marker()
                .frame(minWidth: style.fontSize * 1.2, alignment: .trailing)
            Text(inline(text))
                .strikethrough(done)
                .foregroundStyle(done ? .secondary : .primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, CGFloat(indent) * style.fontSize * 1.4)
    }

    /// 줄 안 서식 + `코드` 부분에 옅은 바탕
    private func inline(_ text: String) -> AttributedString {
        var s = EvMarkdown.inline(text)
        for run in s.runs where run.inlinePresentationIntent?.contains(.code) == true {
            s[run.range].backgroundColor = Color.primary.opacity(0.09)
        }
        return s
    }

    private static func headingScale(_ level: Int) -> CGFloat {
        switch level {
        case 1: 1.7
        case 2: 1.4
        case 3: 1.2
        default: 1.05
        }
    }
}
