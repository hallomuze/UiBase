//
//  EvCameraCaptureView.swift
//  UiBase
//
//  시스템 카메라 화면을 띄워 사진 한 장을 찍어 받는다. 찍은 사진은 앨범에 저장하지 않는다.
//  ⚠️ 앱 Info.plist 에 NSCameraUsageDescription 이 있어야 한다.
//  찍기 또는 취소하면 스스로 닫힌다 (.sheet / .fullScreenCover 로 띄운다).
//

#if os(iOS)
import SwiftUI
import UIKit

public struct EvCameraCaptureView: UIViewControllerRepresentable {
    /// 찍은 사진 (원본 크기, 방향 정보 포함)
    public let onCapture: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    public init(onCapture: @escaping (UIImage) -> Void) {
        self.onCapture = onCapture
    }

    public func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    public func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    public func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    public final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: EvCameraCaptureView
        init(parent: EvCameraCaptureView) { self.parent = parent }

        public func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onCapture(image)
            }
            parent.dismiss()
        }

        public func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
#endif
