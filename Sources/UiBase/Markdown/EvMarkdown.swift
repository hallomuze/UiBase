import Foundation

// MARK: - 가벼운 마크다운 (메모·노트용)
//
// 외부 라이브러리 없이 자주 쓰는 블록만 다룬다. 파서는 순수 함수라 테스트하기 쉽다.
//
//   # 제목 / ## / ###        → heading
//   - 항목, * 항목, + 항목    → bullet (앞 공백 2칸마다 한 단계 들여쓰기)
//   1. 항목, 1) 항목          → numbered (숫자 3자리까지: "2026. 12. 18" 같은 날짜는 목록이 아님)
//   - [ ] 할 일 / - [x] 완료  → task (미리보기에서 눌러 체크하면 원문이 바뀜)
//   > 인용                    → quote
//   ``` 코드 ```              → code
//   ---, ***, ___             → rule
//   나머지                    → paragraph (줄바꿈은 그대로 둔다: 메모에서는 이게 자연스러움)
//
// 줄 안의 **굵게**, *기울임*, `코드`, ~~취소선~~, [링크](url) 는
// EvMarkdown.inline(_:) 이 Foundation 의 AttributedString(markdown:) 으로 처리한다.
//
// 사용 예 (SwiftUI):
//   @State var mode: EvMarkdownMode = .edit
//   EvMarkdownModePicker(mode: $mode)          // 편집 | 미리보기 (⇧⌘P)
//   EvMarkdownEditor(text: $text, mode: mode)  // 모드에 따라 TextEditor ↔ 미리보기

public enum EvMarkdownBlock: Equatable, Sendable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case bullet(indent: Int, text: String)
    case numbered(indent: Int, number: String, text: String)
    /// line: 원문에서 몇 번째 줄인지 (0부터). 체크 토글에 쓴다.
    case task(indent: Int, checked: Bool, text: String, line: Int)
    case quote(String)
    case code(language: String, code: String)
    case rule
}

public enum EvMarkdown {

    // MARK: 블록 파싱

    public static func parse(_ text: String) -> [EvMarkdownBlock] {
        var blocks: [EvMarkdownBlock] = []
        var paragraph: [String] = []
        var quote: [String] = []
        var fence: (language: String, lines: [String])?

        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: "\n"))) }
            if !quote.isEmpty { blocks.append(.quote(quote.joined(separator: "\n"))) }
            paragraph = []
            quote = []
        }

        for (index, raw) in lines(text).enumerated() {
            let line = raw.hasSuffix("\r") ? String(raw.dropLast()) : raw
            let body = line.drop(while: { $0 == " " || $0 == "\t" })
            let indent = indentLevel(line)

            // 코드 블록 안: 닫는 ``` 까지 그대로
            if var open = fence {
                if body.hasPrefix("```") {
                    blocks.append(.code(language: open.language, code: open.lines.joined(separator: "\n")))
                    fence = nil
                } else {
                    open.lines.append(line)
                    fence = open
                }
                continue
            }

            if body.isEmpty { flush(); continue }

            if body.hasPrefix("```") {
                flush()
                fence = (String(body.dropFirst(3)).trimmingCharacters(in: .whitespaces), [])
                continue
            }
            if body.hasPrefix(">") {
                if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: "\n"))); paragraph = [] }
                var rest = body.dropFirst()
                if rest.first == " " { rest = rest.dropFirst() }
                quote.append(String(rest))
                continue
            }

            let block: EvMarkdownBlock? = heading(body) ?? rule(body)
                ?? task(body, indent: indent, line: index) ?? bullet(body, indent: indent)
                ?? numbered(body, indent: indent)
            if let block {
                flush()
                blocks.append(block)
            } else {
                if !quote.isEmpty { blocks.append(.quote(quote.joined(separator: "\n"))); quote = [] }
                paragraph.append(line)
            }
        }
        // 닫히지 않은 코드 블록도 보여 준다 (쓰는 중일 수 있음)
        if let open = fence {
            flush()
            blocks.append(.code(language: open.language, code: open.lines.joined(separator: "\n")))
        }
        flush()
        return blocks
    }

    /// 마크다운 문법을 하나라도 쓴 글인지. (편집/미리보기 스위치를 보여 줄지 정할 때)
    public static func looksLikeMarkdown(_ text: String) -> Bool {
        if parse(text).contains(where: { if case .paragraph = $0 { false } else { true } }) { return true }
        return ["**", "__", "~~", "`", "]("].contains { text.contains($0) }
    }

    /// line 번째 줄의 할 일 체크를 뒤집은 원문. 할 일 줄이 아니면 그대로.
    public static func toggleTask(in text: String, line: Int) -> String {
        var all = lines(text)
        guard all.indices.contains(line) else { return text }
        let current = all[line]
        let body = current.drop(while: { $0 == " " || $0 == "\t" })
        guard task(body, indent: 0, line: line) != nil,
              let open = current.firstIndex(of: "[") else { return text }
        let mark = current.index(after: open)
        let next: Character = current[mark] == " " ? "x" : " "
        all[line] = current.replacingCharacters(in: mark...mark, with: String(next))
        return all.joined(separator: "\n")
    }

    /// Enter 로 줄바꿈이 막 들어간 뒤 부른다. 앞 줄이 목록이면 다음 줄에 같은 표시를 넣는다.
    ///
    ///   "* 사과⏎"   → "* 사과\n* |"       (* - + 그대로)
    ///   "1. 하나⏎"  → "1. 하나\n2. |"     (숫자는 하나씩 늘림)
    ///   "- [x] 끝⏎" → "- [x] 끝\n- [ ] |" (할 일은 빈 칸으로)
    ///   "> 인용⏎"   → "> 인용\n> |"
    ///   "* ⏎"       → "|"                  (빈 항목에서 Enter 면 목록 끝: 표시를 지운다)
    ///
    /// - newlineAt: 방금 들어간 "\n" 의 위치 (글자 수 기준)
    /// - returns: 바뀐 글과 커서 위치(글자 수). 목록 줄이 아니면 nil
    public static func continueList(_ text: String, newlineAt offset: Int) -> (text: String, cursor: Int)? {
        guard offset >= 0, offset < text.count,
              let edit = listEdit(text, newlineAt: text.index(text.startIndex, offsetBy: offset)) else { return nil }
        var out = text
        out.replaceSubrange(edit.range, with: edit.replacement)
        let cursor = text.distance(from: text.startIndex, to: edit.range.lowerBound) + edit.replacement.count
        return (out, cursor)
    }

    /// continueList 와 같은 규칙을 "어디를 무엇으로 바꿀지"로 돌려준다.
    /// 편집기에 글 전체를 다시 넣지 않고 그 부분만 바꿀 때 쓴다 (커서·실행 취소가 자연스럽다).
    public static func listEdit(_ text: String, newlineAt newline: String.Index)
        -> (range: Range<String.Index>, replacement: String)? {
        guard newline < text.endIndex, text[newline] == "\n" else { return nil }
        let lineStart = text[..<newline].lastIndex(of: "\n").map { text.index(after: $0) } ?? text.startIndex
        guard let item = listItem(String(text[lineStart..<newline])) else { return nil }
        let afterNewline = text.index(after: newline)
        if item.isEmpty { return (lineStart..<afterNewline, "") }        // 빈 항목: 표시와 줄바꿈을 지움
        return (afterNewline..<afterNewline, item.next)                  // 다음 표시를 끼워 넣음
    }

    /// 목록 줄이면 다음 줄 표시와 내용이 비었는지
    private static func listItem(_ line: String) -> (next: String, isEmpty: Bool)? {
        let indent = String(line.prefix(while: { $0 == " " || $0 == "\t" }))
        let body = line.dropFirst(indent.count)
        func blank(_ rest: Substring) -> Bool { rest.allSatisfy { $0 == " " || $0 == "\t" } }

        if let m = body.first, "-*+".contains(m) {
            let rest = body.dropFirst()
            // - [ ] 할 일
            if rest.hasPrefix(" ["), rest.count >= 4,
               " xX".contains(rest[rest.index(rest.startIndex, offsetBy: 2)]),
               rest[rest.index(rest.startIndex, offsetBy: 3)] == "]" {
                let after = rest.dropFirst(4)
                if after.isEmpty || after.first == " " {
                    return (indent + "\(m) [ ] ", blank(after))
                }
            }
            // - 항목
            if rest.first == " " { return (indent + "\(m) ", blank(rest)) }
            return nil
        }
        // 1. 항목 / 1) 항목
        let digits = body.prefix(while: \.isASCIIDigitForMarkdown)
        if (1...3).contains(digits.count), let n = Int(digits) {
            let rest = body.dropFirst(digits.count)
            if let dot = rest.first, dot == "." || dot == ")", rest.dropFirst().first == " " {
                return (indent + "\(n + 1)\(dot) ", blank(rest.dropFirst(2)))
            }
            return nil
        }
        // > 인용
        if body.first == ">" {
            return (indent + "> ", blank(body.dropFirst()))
        }
        return nil
    }

    /// 줄 안 서식(**굵게**, *기울임*, `코드`, ~~취소선~~, [링크](url))
    public static func inline(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    // MARK: - 줄 단위 규칙

    /// "\n" 기준으로 나눈다. toggleTask 가 다시 합칠 때 원문이 그대로 유지되도록 같은 방식을 쓴다.
    private static func lines(_ text: String) -> [String] {
        text.components(separatedBy: "\n")
    }

    /// 공백 2칸(탭 1개)마다 한 단계
    private static func indentLevel(_ line: String) -> Int {
        var spaces = 0
        for c in line {
            if c == " " { spaces += 1 } else if c == "\t" { spaces += 2 } else { break }
        }
        return min(spaces / 2, 6)
    }

    private static func heading(_ body: Substring) -> EvMarkdownBlock? {
        let hashes = body.prefix(while: { $0 == "#" }).count
        guard (1...6).contains(hashes) else { return nil }
        let rest = body.dropFirst(hashes)
        guard rest.isEmpty || rest.first == " " else { return nil }
        return .heading(level: hashes, text: rest.trimmingCharacters(in: .whitespaces))
    }

    private static func rule(_ body: Substring) -> EvMarkdownBlock? {
        let chars = body.filter { $0 != " " }
        guard chars.count >= 3, let first = chars.first, "-*_".contains(first),
              chars.allSatisfy({ $0 == first }) else { return nil }
        return .rule
    }

    /// "- [ ] 할 일", "* [x] 완료"
    private static func task(_ body: Substring, indent: Int, line: Int) -> EvMarkdownBlock? {
        guard let marker = body.first, "-*+".contains(marker) else { return nil }
        let rest = body.dropFirst()
        guard rest.hasPrefix(" [") , rest.count >= 4 else { return nil }
        let box = rest[rest.index(rest.startIndex, offsetBy: 2)]
        guard " xX".contains(box), rest[rest.index(rest.startIndex, offsetBy: 3)] == "]" else { return nil }
        let after = rest.dropFirst(4)
        guard after.isEmpty || after.first == " " else { return nil }
        return .task(indent: indent, checked: box != " ",
                     text: after.trimmingCharacters(in: .whitespaces), line: line)
    }

    private static func bullet(_ body: Substring, indent: Int) -> EvMarkdownBlock? {
        guard let marker = body.first, "-*+".contains(marker), body.dropFirst().first == " " else { return nil }
        return .bullet(indent: indent, text: body.dropFirst(2).trimmingCharacters(in: .whitespaces))
    }

    private static func numbered(_ body: Substring, indent: Int) -> EvMarkdownBlock? {
        let digits = body.prefix(while: \.isASCIIDigitForMarkdown)
        guard (1...3).contains(digits.count) else { return nil }
        let rest = body.dropFirst(digits.count)
        guard let dot = rest.first, dot == "." || dot == ")", rest.dropFirst().first == " " else { return nil }
        return .numbered(indent: indent, number: String(digits),
                         text: rest.dropFirst(2).trimmingCharacters(in: .whitespaces))
    }
}

private extension Character {
    var isASCIIDigitForMarkdown: Bool { ("0"..."9").contains(self) }
}
