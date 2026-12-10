//
//  EvClearXButton.swift
//  UiBase
//
//  글자 칸 오른쪽의 ⓧ 지우기 버튼. SwiftUI TextField 에는 기본 지우기 버튼이 없다.
//

import SwiftUI

extension View {
    /// 글자가 있을 때만 칸 오른쪽 끝에 ⓧ 버튼을 보여, 누르면 한 번에 지운다.
    /// - Parameters:
    ///   - text: 지울 글자
    ///   - reservesSpace: true 면 버튼 자리만큼 오른쪽을 비워, 글자가 버튼 밑으로 들어가지 않는다
    ///   - symbolFont: ⓧ 아이콘 크기
    ///   - tint: ⓧ 아이콘 색
    ///   - accessibilityLabel: VoiceOver 가 읽는 이름. 앱의 String Catalog 에서 번역된다.
    public func evClearXButton(text: Binding<String>,
                        reservesSpace: Bool = true,
                        symbolFont: Font = .body,
                        tint: HierarchicalShapeStyle = .tertiary,
                        accessibilityLabel: LocalizedStringKey = "Clear Text") -> some View {
        let hasText = !text.wrappedValue.isEmpty
        let tapSize: CGFloat = 32 // 누르기 쉬운 최소 크기
        return padding(.trailing, reservesSpace && hasText ? tapSize - 6 : 0)
            .overlay(alignment: .trailing) {
                if hasText {
                    Button {
                        text.wrappedValue = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(symbolFont)
                            .foregroundStyle(tint)
                            .frame(width: tapSize, height: tapSize)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(accessibilityLabel))
                }
            }
    }
}
