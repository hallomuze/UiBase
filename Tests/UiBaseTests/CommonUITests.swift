import XCTest
@testable import UiBase

final class CommonUITests: XCTestCase {
    // MARK: EvAspectFillCropMath

    func testRenderedSizeFillsWindow() {
        // 가로로 긴 사진을 정사각형 창에 꽉 채우면 높이가 창과 같다
        let size = EvAspectFillCropMath.renderedSize(imageSize: CGSize(width: 400, height: 200),
                                                    window: CGSize(width: 100, height: 100), scale: 1)
        XCTAssertEqual(size.width, 200, accuracy: 0.001)
        XCTAssertEqual(size.height, 100, accuracy: 0.001)
    }

    func testClampedLimitsScaleAndOffset() {
        let image = CGSize(width: 100, height: 100)
        let window = CGSize(width: 100, height: 100)
        // 축소는 1 로, 확대는 maxScale 로 제한
        XCTAssertEqual(EvAspectFillCropMath.clamped(EvAspectFillCrop(scale: 0.5), imageSize: image, window: window).scale, 1)
        XCTAssertEqual(EvAspectFillCropMath.clamped(EvAspectFillCrop(scale: 9), imageSize: image, window: window).scale,
                       EvAspectFillCropMath.defaultMaxScale)
        XCTAssertEqual(EvAspectFillCropMath.clamped(EvAspectFillCrop(scale: 9), imageSize: image, window: window, maxScale: 2).scale, 2)
        // 확대하지 않았으면 이동할 수 없다 (빈틈 방지)
        let still = EvAspectFillCropMath.clamped(EvAspectFillCrop(scale: 1, offset: CGSize(width: 0.3, height: -0.3)),
                                                 imageSize: image, window: window)
        XCTAssertEqual(still.offset, .zero)
        // 2배 확대면 창의 절반(0.5)까지 이동할 수 있다
        let moved = EvAspectFillCropMath.clamped(EvAspectFillCrop(scale: 2, offset: CGSize(width: 0.9, height: -0.2)),
                                                 imageSize: image, window: window)
        XCTAssertEqual(moved.offset.width, 0.5, accuracy: 0.001)
        XCTAssertEqual(moved.offset.height, -0.2, accuracy: 0.001)
    }

    // MARK: Emoji line break

    func testEmojiKeepsWithPreviousWord() {
        XCTAssertEqual("Merry Christmas 🎄".evKeepingEmojiWithPreviousWord, "Merry Christmas\u{00A0}🎄")
        // 숫자·# 는 이모지로 보지 않는다
        XCTAssertEqual("Room 7 #1".evKeepingEmojiWithPreviousWord, "Room 7 #1")
        XCTAssertTrue(Character("❤️").evIsPictographicEmoji)
        XCTAssertFalse(Character("7").evIsPictographicEmoji)
    }

    // MARK: EvShareResult

    func testShareResultCases() {
        XCTAssertNotEqual(EvShareResult.shared, EvShareResult.cancelled)
    }
}
