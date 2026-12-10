//
//  EvAspectFillCrop.swift
//  UiBase
//
//  사진을 창(사진 칸)에 꽉 채운(aspect-fill) 상태를 기준으로 확대·이동한 값과 그 계산.
//  확대·이동해도 창에 빈틈이 생기지 않게 범위를 제한한다.
//

import CoreGraphics

/// 사진 확대·이동 상태. 기본값 `EvAspectFillCrop()` 은 창을 꽉 채운 처음 상태.
public struct EvAspectFillCrop: Equatable {
    /// 1.0 = 창을 aspect-fill 로 꽉 채운 크기
    public var scale: CGFloat = 1
    /// 창 크기 대비 이동량 (0.1 = 창 너비·높이의 10%)
    public var offset: CGSize = .zero

    public init(scale: CGFloat = 1, offset: CGSize = .zero) {
        self.scale = scale
        self.offset = offset
    }
}

public enum EvAspectFillCropMath {
    public static let defaultMaxScale: CGFloat = 4

    /// 창을 꽉 채운 뒤 `scale` 배 확대했을 때 사진이 그려지는 크기
    public static func renderedSize(imageSize: CGSize, window: CGSize, scale: CGFloat) -> CGSize {
        guard imageSize.width > 0, imageSize.height > 0 else { return window }
        let k = max(window.width / imageSize.width, window.height / imageSize.height) * scale
        return CGSize(width: imageSize.width * k, height: imageSize.height * k)
    }

    /// 창에 빈틈이 생기지 않도록 확대(1...maxScale)와 이동 범위를 제한한 값
    public static func clamped(_ crop: EvAspectFillCrop, imageSize: CGSize, window: CGSize,
                        maxScale: CGFloat = defaultMaxScale) -> EvAspectFillCrop {
        let scale = min(max(crop.scale, 1), maxScale)
        let rendered = renderedSize(imageSize: imageSize, window: window, scale: scale)
        let maxX = max(0, (rendered.width - window.width) / 2) / window.width
        let maxY = max(0, (rendered.height - window.height) / 2) / window.height
        return EvAspectFillCrop(
            scale: scale,
            offset: CGSize(width: min(max(crop.offset.width, -maxX), maxX),
                           height: min(max(crop.offset.height, -maxY), maxY))
        )
    }
}
