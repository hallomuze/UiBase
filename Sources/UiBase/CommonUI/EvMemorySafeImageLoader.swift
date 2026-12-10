//
//  EvMemorySafeImageLoader.swift
//  UiBase
//
//  큰 사진을 **원본 전체를 메모리에 올리지 않고** 원하는 크기로 줄여 읽는다 (ImageIO 썸네일).
//  4800만 화소 사진을 그대로 디코딩하면 수백 MB 를 써서 앱이 강제 종료될 수 있어, 그걸 막는 용도다.
//  - 사진의 회전 방향을 바로잡는다 (결과는 항상 .up)
//  - 위치 등 원본 메타데이터는 결과에 들어가지 않는다
//

#if canImport(UIKit)
import Foundation
import ImageIO
import UIKit

/// 줄여 읽을 사진이 어디 있는지
public enum EvImageSource: Sendable {
    /// 메모리에 있는 이미지 데이터 (JPEG, HEIC 등)
    case data(Data)
    /// 파일 (원본을 통째로 읽지 않아 가장 가볍다)
    case fileURL(URL)
}

public enum EvMemorySafeImageLoader {
    /// 백그라운드에서 줄여 읽는다. 긴 변이 `maxPixelSize` 를 넘지 않는다.
    public static func load(_ source: EvImageSource, maxPixelSize: Int) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            loadSynchronously(source, maxPixelSize: maxPixelSize)
        }.value?.value
    }

    /// 지금 스레드에서 바로 줄여 읽는다. 이미 백그라운드에 있을 때(예: 파일 전달 콜백 안)만 쓴다.
    public static func loadSynchronously(_ source: EvImageSource, maxPixelSize: Int) -> EvUncheckedSendableBox<UIImage>? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        let imageSource: CGImageSource? = switch source {
        case .data(let data): CGImageSourceCreateWithData(data as CFData, sourceOptions)
        case .fileURL(let url): CGImageSourceCreateWithURL(url as CFURL, sourceOptions)
        }
        guard let imageSource else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else { return nil }
        return EvUncheckedSendableBox(UIImage(cgImage: cgImage, scale: 1, orientation: .up))
    }
}
#endif
