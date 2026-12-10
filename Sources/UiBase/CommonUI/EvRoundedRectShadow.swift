//
//  EvRoundedRectShadow.swift
//  UiBase
//
//  스크롤이 버벅이지 않는 가벼운 그림자.
//
//  [기존 문제] 이미지·글자가 많은 뷰에 .shadow() 를 바로 걸면, SwiftUI 는 그림자 모양을 알기 위해
//  내용 전체를 화면 밖에 한 번 더 그린다(오프스크린 렌더링). 이게 매 프레임 일어나서
//  카드 여러 장이 있는 목록을 스크롤하면 프레임이 떨어진다.
//
//      content.shadow(radius: 10)                     content.evRoundedRectShadow(cornerRadius: 14, radius: 10)
//      ┌─────────────┐                                ┌─────────────┐
//      │ 사진+글자…  │ ← 내용 전체로 그림자 계산       │ 사진+글자…  │ ← 내용은 그대로 그림
//      └─────────────┘   (매 프레임, 비쌈)             └─────────────┘
//                                                      ▒▒▒▒▒▒▒▒▒▒▒▒▒▒  ← 뒤에 깐 단순한 둥근 사각형에만 그림자
//                                                                          (모양이 단순해 거의 공짜)
//
//  [효과] 보이는 그림자는 같고, 카드가 많은 화면을 스크롤해도 부드럽다.
//  ⚠️ 불투명한 내용 전용. 내용이 투명하면 뒤에 깐 사각형이 비쳐 보인다.
//

import SwiftUI

extension View {
    /// - Parameters:
    ///   - cornerRadius: 내용과 같은 모서리 반경
    ///   - color: 그림자 색 (투명도 포함)
    ///   - radius: 그림자 번짐 정도
    ///   - x: 가로 이동
    ///   - y: 세로 이동
    public func evRoundedRectShadow(cornerRadius: CGFloat,
                             color: Color = .black.opacity(0.18),
                             radius: CGFloat,
                             x: CGFloat = 0,
                             y: CGFloat = 0) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(Color.black)
                .shadow(color: color, radius: radius, x: x, y: y)
        }
    }
}
