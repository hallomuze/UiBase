//
//  EvRoundedRectShadow.swift
//  UiBase
//
//  가벼운 그림자. 내용에 직접 shadow 를 걸면 매 프레임 오프스크린 렌더링이 생겨 스크롤이 느려진다.
//  같은 모양의 둥근 사각형에 그림자를 그려 뒤에 깔아 그 비용을 없앤다.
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
