//
//  EvDebugCenterConfig.swift
//  UiBase / DebugCenter
//
//  앱마다 다른 부분(상태 덤프, 전용 버튼, 전용 섹션, 데이터 폴더)을 주입하는 설정.
//  공통 기능(로그 콘솔, 파일, 시간 조작, 알림, UserDefaults, 성능 도구)은 UiBase 가 제공한다.
//

import SwiftUI

/// Debug Center 의 "도구" 탭에 버튼으로 나오는 앱 전용 동작 (시드 데이터 주입, 상태 리셋 등)
public struct EvDebugAction: Identifiable {
    public let id = UUID()
    public let title: String
    public let isDestructive: Bool
    public let run: @MainActor () -> Void

    public init(_ title: String, destructive: Bool = false, _ run: @escaping @MainActor () -> Void) {
        self.title = title
        self.isDestructive = destructive
        self.run = run
    }
}

/// 앱이 직접 그리는 섹션. 원하는 탭에 끼워 넣는다.
///
///     EvDebugSection("과금", tab: .overview) {
///         Toggle("PRO 강제", isOn: $forcePro)
///     }
///
/// 자주 쓰는 섹션은 `pinned: true` 로 탭 맨 위에 두고, `highlight` 색으로 눈에 띄게 할 수 있다.
///
///     EvDebugSection("앱 전환", tab: .overview, pinned: true, highlight: .orange) { ... }
public struct EvDebugSection: Identifiable {
    public enum Tab: Sendable { case overview, data, tools }

    public let id = UUID()
    public let title: String
    public let tab: Tab
    /// true 면 탭 맨 위(공용 섹션보다 위)에 놓인다.
    public let pinned: Bool
    /// 지정하면 제목을 이 색으로, 행 배경을 옅은 같은 색으로 칠한다.
    public let highlight: Color?
    let content: @MainActor () -> AnyView

    public init<Content: View>(_ title: String, tab: Tab = .overview,
                               pinned: Bool = false, highlight: Color? = nil,
                               @ViewBuilder content: @escaping @MainActor () -> Content) {
        self.title = title
        self.tab = tab
        self.pinned = pinned
        self.highlight = highlight
        self.content = { AnyView(content()) }
    }
}

/// 켜고 끌 수 있는 공통 기능
public struct EvDebugFeatures: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    /// EvClock 시간 조작
    public static let clock         = EvDebugFeatures(rawValue: 1 << 0)
    /// 로컬 알림 권한/예약 목록/테스트 알림
    public static let notifications = EvDebugFeatures(rawValue: 1 << 1)
    /// dataDirectory 안의 파일 보기/삭제
    public static let dataFiles     = EvDebugFeatures(rawValue: 1 << 2)
    /// UserDefaults 키 목록/삭제
    public static let userDefaults  = EvDebugFeatures(rawValue: 1 << 3)
    /// 느린 작업/로그 폭탄/에러 샘플/뷰 계층 덤프
    public static let perfTools     = EvDebugFeatures(rawValue: 1 << 4)
    /// StoreKit 2 상품/보유 내역/구매 복원 (storeKitProductIDs 필요)
    public static let storeKit      = EvDebugFeatures(rawValue: 1 << 5)

    public static let standard: EvDebugFeatures = [.clock, .notifications, .dataFiles, .userDefaults, .perfTools]
    public static let all: EvDebugFeatures = [.standard, .storeKit]
}

public struct EvDebugCenterConfig {
    /// 화면 제목
    public var title: String = "🐞 Debug Center"

    /// 공통 기능 선택
    public var features: EvDebugFeatures = .standard

    /// "개요 > 앱 상태"에 보여 줄 키-값 (열 때마다 호출)
    public var info: @MainActor () -> [String: String] = { [:] }

    /// 앱 전용 섹션
    public var sections: [EvDebugSection] = []

    /// "도구 > 앱 전용 액션" 버튼
    public var actions: [EvDebugAction] = []

    /// "데이터" 탭에서 살펴볼 폴더. 기본값은 앱의 Application Support.
    public var dataDirectory: URL = EvDebugPaths.appSupport

    /// 데이터 폴더에서 보여 줄 확장자 (비우면 모든 파일)
    public var dataFileExtensions: Set<String> = ["json", "bak", "plist", "txt", "sqlite"]

    /// "모든 데이터 삭제" 동작. nil 이면 데이터 폴더의 대상 파일을 지우고 앱을 종료한다.
    public var wipeData: (@MainActor () -> Void)?

    /// StoreKit 섹션에서 불러올 상품 ID
    public var storeKitProductIDs: [String] = []

    /// "도구 > 메모"에 보여 줄 자유 텍스트 (로드맵, 테스트 계정 등)
    public var notes: String?

    public init() {}

    public init(_ build: (inout EvDebugCenterConfig) -> Void) {
        build(&self)
    }
}
