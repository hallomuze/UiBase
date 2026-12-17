//
//  EvDebugCenter.swift
//  UiBase / DebugCenter
//
//  Debug Center 진입점 모음 (iOS / macOS 공용).
//
//  1) 앱 시작 시 설정 등록
//       EvDebugCenter.configuration = { EvDebugCenterConfig { $0.info = { ["user": id] } } }
//  2) 여는 방법 (원하는 것만)
//       - 어디서나:      EvDebugCenter.present()
//       - SwiftUI 시트:  .evDebugCenterSheet(isPresented: $show)
//       - 단축키:        .evDebugCenterShortcut()          // 기본 ⌘⌥D (Mac, iPad 키보드, 시뮬레이터)
//       - 메뉴 막대:     .commands { EvDebugCenterCommands() }
//       - iOS 제스처:    EvDebugCenter.installGesture(on: window)   // 세 손가락 길게 누르기
//       - 직접 배치:     NavigationLink("Debug") { EvDebugCenterView() }
//
//  진입점은 보통 `#if DEBUG` 안에 두는 것을 권장한다.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

@MainActor
public enum EvDebugCenter {
    /// 화면을 열 때마다 호출되어 설정을 만든다.
    public static var configuration: () -> EvDebugCenterConfig = { EvDebugCenterConfig() }

    #if os(iOS)
    /// 맨 위 화면 위에 시트로 띄운다. 이미 떠 있으면 무시.
    public static func present() {
        guard let top = EvDebugPlatform.topViewController() else {
            EvLog.warning("Debug Center 표시 실패: 최상단 화면 없음", .debugtool); return
        }
        if top is EvDebugCenterHostingController { return }
        let host = EvDebugCenterHostingController(rootView: AnyView(EmptyView()))
        host.rootView = AnyView(EvDebugCenterView(config: configuration()) { [weak host] in
            host?.dismiss(animated: true)
        })
        host.sheetPresentationController?.prefersGrabberVisible = true
        top.present(host, animated: true)
    }

    /// 세 손가락 길게 누르기로 Debug Center 를 연다. (SceneDelegate 등에서 window 생성 직후 호출)
    public static func installGesture(on window: UIWindow, touches: Int = 3, minimumDuration: TimeInterval = 0.5) {
        let gesture = UILongPressGestureRecognizer(target: EvDebugGestureTarget.shared,
                                                   action: #selector(EvDebugGestureTarget.fire(_:)))
        gesture.numberOfTouchesRequired = touches
        gesture.minimumPressDuration = minimumDuration
        gesture.cancelsTouchesInView = false
        window.addGestureRecognizer(gesture)
    }

    #elseif os(macOS)
    private static var window: NSWindow?

    /// 별도 창으로 띄운다. 이미 있으면 앞으로 가져온다.
    public static func present() {
        let config = configuration()
        let debugWindow = window ?? {
            let created = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 780),
                                   styleMask: [.titled, .closable, .resizable, .miniaturizable],
                                   backing: .buffered, defer: false)
            created.isReleasedWhenClosed = false
            created.center()
            window = created
            return created
        }()
        debugWindow.title = config.title
        debugWindow.contentViewController = NSHostingController(rootView: EvDebugCenterView(config: config) {
            EvDebugCenter.window?.close()
        })
        debugWindow.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
    #endif
}

#if os(iOS)
/// 중복 표시를 막기 위한 표식 클래스
final class EvDebugCenterHostingController: UIHostingController<AnyView> {}

@MainActor
final class EvDebugGestureTarget: NSObject {
    static let shared = EvDebugGestureTarget()
    @objc func fire(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        EvDebugCenter.present()
    }
}
#endif

// MARK: - SwiftUI helpers

public extension View {
    /// Debug Center 를 시트로 연다.
    func evDebugCenterSheet(isPresented: Binding<Bool>, config: EvDebugCenterConfig? = nil) -> some View {
        sheet(isPresented: isPresented) {
            EvDebugCenterView(config: config ?? EvDebugCenter.configuration())
                #if os(macOS)
                .frame(minWidth: 680, minHeight: 680)
                #endif
        }
    }

    /// 키보드 단축키(기본 ⌘⌥D)로 Debug Center 를 연다. Mac, 키보드 달린 iPad, 시뮬레이터에서 동작.
    func evDebugCenterShortcut(_ key: KeyEquivalent = "d",
                               modifiers: EventModifiers = [.command, .option]) -> some View {
        background {
            Button("Debug Center") { EvDebugCenter.present() }
                .keyboardShortcut(key, modifiers: modifiers)
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// 메뉴 막대(Mac) / 키보드 단축키 메뉴(iPad)에 "Debug" 메뉴를 추가한다.
///
///     WindowGroup { ContentView() }
///         .commands { EvDebugCenterCommands() }
public struct EvDebugCenterCommands: Commands {
    public init() {}
    public var body: some Commands {
        CommandMenu("Debug") {
            Button("Debug Center") { EvDebugCenter.present() }
                .keyboardShortcut("d", modifiers: [.command, .option])
        }
    }
}

// MARK: - Platform helpers

@MainActor
enum EvDebugPlatform {
    static func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }

    /// iOS: 공유 시트, macOS: Finder 에서 선택해 보여 준다.
    static func share(_ url: URL) {
        #if os(iOS)
        guard let top = topViewController() else { return }
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        top.present(activity, animated: true)
        #elseif os(macOS)
        NSWorkspace.shared.activateFileViewerSelecting([url])
        #endif
    }

    static var shareLabel: String {
        #if os(macOS)
        "Finder에서 보기"
        #else
        "공유"
        #endif
    }

    /// 앱 종료 (데이터 초기화 후 깨끗하게 다시 시작하기 위함)
    static func terminate() {
        #if os(macOS)
        NSApp.terminate(nil)
        #else
        exit(0)
        #endif
    }

    #if os(iOS)
    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var current = scene?.keyWindow?.rootViewController ?? scene?.windows.first?.rootViewController
        while let presented = current?.presentedViewController { current = presented }
        return current
    }
    #endif

    /// 현재 화면의 뷰 계층 문자열 (비공개 API 이므로 DEBUG 빌드에서만)
    static func viewHierarchyDump() -> String {
        #if DEBUG
        #if os(iOS)
        return topViewController()?.view.value(forKey: "recursiveDescription") as? String ?? "-"
        #elseif os(macOS)
        let view = NSApp.windows.first { $0.isVisible && $0 !== NSApp.keyWindow }?.contentView
            ?? NSApp.mainWindow?.contentView
        return view?.value(forKey: "_subtreeDescription") as? String ?? "-"
        #else
        return "-"
        #endif
        #else
        return "(RELEASE 빌드에서는 지원하지 않음)"
        #endif
    }
}

// MARK: - Shared colors

extension Color {
    static var evDebugRowBackground: Color {
        #if os(iOS)
        Color(uiColor: .secondarySystemGroupedBackground)
        #else
        Color(nsColor: .controlBackgroundColor)
        #endif
    }
    static var evDebugBarBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }
}
