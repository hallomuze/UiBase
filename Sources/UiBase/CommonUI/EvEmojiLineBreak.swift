//
//  EvEmojiLineBreak.swift
//  UiBase
//
//  이모지가 앞 단어와 떨어져 혼자 다음 줄로 넘어가지 않게 한다.
//
//  [기존 문제] 일반 띄어쓰기는 줄바꿈 지점이 될 수 있어서, 칸이 좁으면 이모지만 다음 줄로 떨어진다.
//
//      Text("Merry Christmas 🎄")          Text("Merry Christmas 🎄".evKeepingEmojiWithPreviousWord)
//      ┌──────────────────┐                ┌──────────────────┐
//      │ Merry Christmas  │                │ Merry            │
//      │ 🎄               │  ← 혼자 남음    │ Christmas 🎄     │  ← 앞 단어와 함께 넘어감
//      └──────────────────┘                └──────────────────┘
//
//  [해결] 이모지 바로 앞의 띄어쓰기만 줄바꿈 없는 공백(U+00A0)으로 바꾼다.
//  글자 모양은 똑같고, 줄바꿈이 필요하면 "앞 단어 + 이모지"가 한 덩어리로 다음 줄로 간다.
//

extension String {
    /// 이모지 바로 앞의 띄어쓰기를 줄바꿈 없는 공백(U+00A0)으로 바꾼 글자.
    /// 칸이 좁아도 "Merry Christmas 🎄" 의 🎄 만 다음 줄로 떨어지지 않고 앞 단어와 함께 넘어간다.
    public var evKeepingEmojiWithPreviousWord: String {
        var result = ""
        result.reserveCapacity(count)
        let chars = Array(self)
        for (i, ch) in chars.enumerated() {
            if ch == " ", i + 1 < chars.count, chars[i + 1].evIsPictographicEmoji {
                result.append("\u{00A0}")
            } else {
                result.append(ch)
            }
        }
        return result
    }
}

extension Character {
    /// 그림으로 보이는 이모지인지 (숫자·# 처럼 이모지 속성만 있는 글자는 제외)
    public var evIsPictographicEmoji: Bool {
        guard let first = unicodeScalars.first else { return false }
        return first.properties.isEmojiPresentation
            || (first.properties.isEmoji && unicodeScalars.count > 1)
            || (first.properties.isEmoji && first.value > 0x238C)
    }
}
