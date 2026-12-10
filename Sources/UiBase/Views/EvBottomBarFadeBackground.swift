//
//  EvBottomBarFadeBackground.swift
//  UiBase
//
//  화면 아래 버튼 줄 배경. 버튼 줄은 불투명하게, 그 바로 위에는 점점 진해지는 띠를 둔다.
//
//  [기존 문제]
//  - 반투명 바(.bar, material)를 쓰면 뒤로 스크롤되는 사진·칩이 버튼보다 더 도드라져 보인다.
//  - 바를 그냥 불투명하게 하면 경계가 칼같이 잘려, 아래에 내용이 더 있다는 걸 알기 어렵다.
//
//  [모양]
//      ┌──────────────────────────────┐
//      │  스크롤되는 내용 (사진, 칩…)  │
//      │  ░░░░░░░░░░░░░░░░░░░░░░░░░░  │ ┐
//      │  ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒  │ │ fadeHeight: 위는 투명 → 아래로 갈수록 color 로 진해짐
//      │  ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓  │ ┘ (뒤 내용이 가장자리에서만 살짝 비침 = "더 있음" 힌트)
//      │██████████████████████████████│ ┐
//      │█  [ 보내기 ]    [ 저장 ]   █│ │ 버튼 줄: color 로 완전히 가림
//      │██████████████████████████████│ ┘ (아래 안전 영역까지 채움)
//      └──────────────────────────────┘
//
//  [사용] .safeAreaInset(edge: .bottom) { buttons.evBottomBarFadeBackground(.white) }
//

import SwiftUI

extension View {
    /// 버튼 줄은 `color` 로 불투명하게 가리고(아래 안전 영역까지), 그 **위쪽 바깥**에 `fadeHeight` 높이의 띠를 둔다.
    /// 띠는 버튼에 가까울수록 진해져, 뒤 내용은 가장자리에서만 살짝 비친다
    /// → 아래로 스크롤할 내용이 더 있다는 것만 알리고, 버튼보다 도드라지지 않는다.
    public func evBottomBarFadeBackground(_ color: Color, fadeHeight: CGFloat = 28) -> some View {
        background {
            color.ignoresSafeArea(edges: .bottom)
        }
        .background(alignment: .top) {
            LinearGradient(stops: [
                .init(color: color.opacity(0.0), location: 0.0),
                .init(color: color.opacity(0.6), location: 0.5),
                .init(color: color, location: 1.0),
            ], startPoint: .top, endPoint: .bottom)
            .frame(height: fadeHeight)
            .offset(y: -fadeHeight)
            .allowsHitTesting(false)
        }
    }
}
