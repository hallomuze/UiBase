//
//  EvActivityShareSheet.swift
//  UiBase
//
//  시스템 공유 시트(UIActivityViewController). ShareLink 와 달리 실제로 보냈는지, 취소했는지 알려 준다.
//  .sheet(item:) 로 띄우고, 결과를 받으면 쓰는 쪽에서 item 을 nil 로 돌려 닫는다.
//

/// 공유 시트를 닫은 결과
public enum EvShareResult: Equatable {
    /// 앱을 골라 보냈다 (메시지 전송, 저장 등)
    case shared
    /// 아무것도 하지 않고 닫았다
    case cancelled
}

#if os(iOS)
import SwiftUI
import UIKit


public struct EvActivityShareSheet: UIViewControllerRepresentable {
    /// 공유할 것 (URL, UIImage, String 등)
    public let items: [Any]
    public let onFinish: (EvShareResult) -> Void

    public init(items: [Any], onFinish: @escaping (EvShareResult) -> Void) {
        self.items = items
        self.onFinish = onFinish
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in
            onFinish(completed ? .shared : .cancelled)
        }
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// 공유할 파일 하나. `.sheet(item:)` 에 바로 쓸 수 있게 Identifiable.
public struct EvShareFileItem: Identifiable {
    public let id = UUID()
    public let url: URL

    public init(url: URL) {
        self.url = url
    }
}
#endif
