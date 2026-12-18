#if os(macOS)
import AppKit

extension EvMarkdown {
    /// 커서 바로 앞이 줄바꿈이고 그 앞 줄이 목록이면, 다음 표시를 텍스트 뷰에 직접 넣는다.
    /// 커서는 넣은 표시 바로 뒤에 남고, ⌘Z 로 되돌릴 수 있다.
    /// - returns: 바꿨으면 true
    @MainActor @discardableResult
    public static func continueList(in textView: NSTextView) -> Bool {
        guard !textView.hasMarkedText() else { return false }   // 한글 조합 중이면 건드리지 않음
        let selected = textView.selectedRange()
        let string = textView.string
        guard selected.length == 0, selected.location > 0,
              let cursor = Range(NSRange(location: selected.location, length: 0), in: string)?.lowerBound,
              let edit = listEdit(string, newlineAt: string.index(before: cursor)) else { return false }
        let range = NSRange(edit.range, in: string)
        // 키보드로 친 것과 같은 경로로 넣어야 SwiftUI 가 바뀐 글을 받아들인다 (실행 취소도 됨)
        textView.insertText(edit.replacement, replacementRange: range)
        return true
    }
}

#endif
