import Foundation
import CoreGraphics

#if DEBUG
/// Lightweight assertions run once at launch in DEBUG builds (no XCTest host required).
enum FrameMathTests {
    static func runSmokeChecks() {
        let root: TileNode = .row(
            id: UUID(),
            weight: 1,
            children: [
                .slot(SlotConfig(name: "L", weight: 0.75)),
                .column(
                    id: UUID(),
                    weight: 0.25,
                    children: [
                        .slot(SlotConfig(name: "T", weight: 1)),
                        .slot(SlotConfig(name: "B", weight: 1)),
                    ]
                ),
            ]
        )
        let frames = FrameMath.layout(root: root, in: CGRect(x: 0, y: 0, width: 1000, height: 800), margin: 10)
        assert(frames.count == 3, "expected 3 slots")
        let ide = frames[0].frame
        assert(ide.width > 600 && ide.width < 800, "IDE should be ~75% after margins")
        let top = frames[1].frame
        let bottom = frames[2].frame
        assert(top.maxY >= bottom.maxY, "first column child should be above second (AppKit Y-up)")
        print("[TileBoard] FrameMath smoke checks passed")
    }
}
#endif
