//
//  EvDimmedHintLabel.swift
//  UiBase
//
//  그림·사진 위에 띄우는 짧은 안내. 진한 반투명 바탕 + 흰 글씨라 어떤 그림 위에서도 읽힌다.
//  터치는 통과시키고, isVisible 이 바뀌면 서서히 나타나고 사라진다.
//  언제 보일지(처음 잠깐, 조작하는 동안 등)와 놓을 위치는 쓰는 쪽에서 정한다. 바깥 여백은 없다.
//

import SwiftUI

public struct EvDimmedHintLabel<Content: View>: View {
    public let isVisible: Bool
    /// 바탕 모서리 반경
    public var cornerRadius: CGFloat = 10
    public var font: Font = .footnote.weight(.semibold)
    /// 최대 줄 수. 넘치면 말줄임
    public var maxLines: Int = 2
    /// 글자와 바탕 가장자리 사이 (바탕 안쪽 여백)
    public var contentInsets = EdgeInsets(top: 7, leading: 12, bottom: 7, trailing: 12)
    /// 검은 바탕 진하기 (0...1)
    public var backgroundOpacity: Double = 0.6
    @ViewBuilder public var content: () -> Content

    public init(isVisible: Bool,
                cornerRadius: CGFloat = 10,
                font: Font = .footnote.weight(.semibold),
                maxLines: Int = 2,
                contentInsets: EdgeInsets = EdgeInsets(top: 7, leading: 12, bottom: 7, trailing: 12),
                backgroundOpacity: Double = 0.6,
                @ViewBuilder content: @escaping () -> Content) {
        self.isVisible = isVisible
        self.cornerRadius = cornerRadius
        self.font = font
        self.maxLines = maxLines
        self.contentInsets = contentInsets
        self.backgroundOpacity = backgroundOpacity
        self.content = content
    }

    public var body: some View {
        content()
            .font(font)
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .lineLimit(maxLines)
            .fixedSize(horizontal: false, vertical: true)
            .padding(contentInsets)
            .background(.black.opacity(backgroundOpacity), in: RoundedRectangle(cornerRadius: cornerRadius))
            .opacity(isVisible ? 1 : 0)
            .animation(.easeInOut(duration: 0.3), value: isVisible)
            .allowsHitTesting(false)
            .accessibilityHidden(!isVisible)
    }
}
