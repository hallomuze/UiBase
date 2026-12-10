//
//  EvPhotoLibrarySaver.swift
//  UiBase
//
//  이미지 파일을 사진 앨범에 저장한다. 저장 전용(추가만) 권한을 요청한다.
//  ⚠️ 앱 Info.plist 에 NSPhotoLibraryAddUsageDescription 이 있어야 한다.
//

import Foundation
import Photos

public enum EvPhotoLibrarySaver {
    public enum SaveError: Error {
        /// 사용자가 사진 접근을 허용하지 않았다 (설정에서 바꿀 수 있다)
        case accessDenied
    }

    /// `fileURL` 의 이미지(JPEG, PNG, HEIC)를 앨범에 저장한다.
    public static func saveImageFile(at fileURL: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw SaveError.accessDenied }
        try await PHPhotoLibrary.shared().performChanges({ @Sendable in
            _ = PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: fileURL)
        })
    }
}
