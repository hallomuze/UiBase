import XCTest
#if os(macOS)
import AppKit
#endif
@testable import UiBase

final class EvMarkdownTests: XCTestCase {
    func testBlocks() {
        let text = """
        # 회의 메모
        첫 줄
        둘째 줄

        - 사과
          - 작은 사과
        1. 하나
        - [ ] 할 일
        - [x] 끝난 일
        > 인용
        ---
        ```swift
        let a = 1
        ```
        """
        XCTAssertEqual(EvMarkdown.parse(text), [
            .heading(level: 1, text: "회의 메모"),
            .paragraph("첫 줄\n둘째 줄"),
            .bullet(indent: 0, text: "사과"),
            .bullet(indent: 1, text: "작은 사과"),
            .numbered(indent: 0, number: "1", text: "하나"),
            .task(indent: 0, checked: false, text: "할 일", line: 7),
            .task(indent: 0, checked: true, text: "끝난 일", line: 8),
            .quote("인용"),
            .rule,
            .code(language: "swift", code: "let a = 1"),
        ])
    }

    func testNotMarkdown() {
        // 해시태그, 음수, 단축키 표기 등은 마크다운으로 보지 않는다
        XCTAssertFalse(EvMarkdown.looksLikeMarkdown("#태그 메모\n-3도\n⌥⌘C 로 경로 복사"))
        XCTAssertEqual(EvMarkdown.parse("#태그"), [.paragraph("#태그")])
        XCTAssertTrue(EvMarkdown.looksLikeMarkdown("제목\n- 항목"))
        XCTAssertTrue(EvMarkdown.looksLikeMarkdown("이건 **중요**"))
    }

    func testToggleTaskKeepsOtherLines() {
        let text = "할 일\r\n  - [ ] 우유\n- [X] 빵"
        XCTAssertEqual(EvMarkdown.toggleTask(in: text, line: 1), "할 일\r\n  - [x] 우유\n- [X] 빵")
        XCTAssertEqual(EvMarkdown.toggleTask(in: text, line: 2), "할 일\r\n  - [ ] 우유\n- [ ] 빵")
        XCTAssertEqual(EvMarkdown.toggleTask(in: text, line: 0), text)   // 할 일 줄이 아님
        XCTAssertEqual(EvMarkdown.toggleTask(in: text, line: 9), text)
    }

    func testUnclosedCodeStillShows() {
        XCTAssertEqual(EvMarkdown.parse("```\nprint(1)"), [.code(language: "", code: "print(1)")])
    }

    func testInlineBold() {
        let s = EvMarkdown.inline("**굵게** 보통")
        XCTAssertEqual(String(s.characters), "굵게 보통")
    }

    func testContinueList() {
        func cont(_ before: String, _ after: String = "") -> String? {
            // before 끝에서 Enter 를 친 상태: before + "\n" + after, 커서는 줄바꿈 바로 뒤
            let text = before + "\n" + after
            guard let r = EvMarkdown.continueList(text, newlineAt: before.count) else { return nil }
            var out = r.text
            out.insert("|", at: out.index(out.startIndex, offsetBy: r.cursor))
            return out
        }
        XCTAssertEqual(cont("* 사과"), "* 사과\n* |")
        XCTAssertEqual(cont("메모\n- 사과"), "메모\n- 사과\n- |")
        XCTAssertEqual(cont("  + 작은 사과"), "  + 작은 사과\n  + |")
        XCTAssertEqual(cont("1. 하나"), "1. 하나\n2. |")
        XCTAssertEqual(cont("9) 아홉"), "9) 아홉\n10) |")
        XCTAssertEqual(cont("- [x] 끝난 일"), "- [x] 끝난 일\n- [ ] |")
        XCTAssertEqual(cont("> 인용"), "> 인용\n> |")
        XCTAssertEqual(cont("* 사과", "다음 줄"), "* 사과\n* |다음 줄")
        // 빈 항목에서 Enter: 목록 끝
        XCTAssertEqual(cont("* 사과\n* "), "* 사과\n|")
        XCTAssertEqual(cont("2. "), "|")
        XCTAssertEqual(cont("- [ ] "), "|")
        // 목록이 아닌 줄
        XCTAssertNil(cont("그냥 글"))
        XCTAssertNil(cont("**굵게**"))
        XCTAssertNil(cont("---"))
        XCTAssertNil(cont("2026. 12. 18"))
        XCTAssertNil(EvMarkdown.continueList("abc", newlineAt: 1))   // 줄바꿈 자리가 아님
    }

    #if os(macOS)
    @MainActor
    func testTextViewKeepsCursorInMiddleOfDocument() {
        let tv = NSTextView()
        tv.string = "제목\n* 사과\n* 배\n끝"
        // "* 사과" 끝에서 Enter
        let end = (tv.string as NSString).range(of: "* 사과").upperBound
        tv.setSelectedRange(NSRange(location: end, length: 0))
        tv.insertText("\n", replacementRange: tv.selectedRange())
        XCTAssertTrue(EvMarkdown.continueList(in: tv))
        XCTAssertEqual(tv.string, "제목\n* 사과\n* \n* 배\n끝")
        // 커서는 새 "* " 바로 뒤 (문서 끝이 아님)
        tv.insertText("귤", replacementRange: tv.selectedRange())
        XCTAssertEqual(tv.string, "제목\n* 사과\n* 귤\n* 배\n끝")

        // 빈 항목에서 Enter → 표시가 지워지고 커서는 그 줄에
        tv.insertText("\n", replacementRange: tv.selectedRange())
        XCTAssertTrue(EvMarkdown.continueList(in: tv))
        tv.insertText("\n", replacementRange: tv.selectedRange())
        XCTAssertTrue(EvMarkdown.continueList(in: tv))
        tv.insertText("다음 글", replacementRange: tv.selectedRange())
        XCTAssertEqual(tv.string, "제목\n* 사과\n* 귤\n다음 글\n* 배\n끝")

        // 목록이 아닌 줄은 그대로
        tv.insertText("\n", replacementRange: tv.selectedRange())
        XCTAssertFalse(EvMarkdown.continueList(in: tv))
    }
    #endif
}
