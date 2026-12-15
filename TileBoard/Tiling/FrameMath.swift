import Foundation
import CoreGraphics

/// Pure frame computation for a tile tree. No AppKit dependency.
enum FrameMath {
    /// Layout `root` into `bounds`, inserting `margin` gaps between siblings.
    ///
    /// Coordinate space matches AppKit (`origin` at bottom-left). For columns,
    /// the first child is placed at the **top** of the screen.
    static func layout(root: TileNode, in bounds: CGRect, margin: CGFloat) -> [SlotFrame] {
        let padded = bounds.insetBy(dx: margin / 2, dy: margin / 2)
        return layoutNode(root, in: padded, margin: margin)
    }

    private static func layoutNode(_ node: TileNode, in bounds: CGRect, margin: CGFloat) -> [SlotFrame] {
        switch node {
        case .slot(let slot):
            return [SlotFrame(slot: slot, frame: bounds)]
        case .row(_, _, let children):
            return splitHorizontal(children, in: bounds, margin: margin)
        case .column(_, _, let children):
            return splitVertical(children, in: bounds, margin: margin)
        }
    }

    private static func splitHorizontal(_ children: [TileNode], in bounds: CGRect, margin: CGFloat) -> [SlotFrame] {
        guard !children.isEmpty else { return [] }
        let totalWeight = children.map(\.weight).reduce(0, +)
        guard totalWeight > 0 else { return [] }

        let gaps = CGFloat(max(children.count - 1, 0)) * margin
        let usable = max(bounds.width - gaps, 0)
        var x = bounds.minX
        var result: [SlotFrame] = []

        for (index, child) in children.enumerated() {
            let width = usable * CGFloat(child.weight / totalWeight)
            let childBounds = CGRect(x: x, y: bounds.minY, width: width, height: bounds.height)
            result.append(contentsOf: layoutNode(child, in: childBounds, margin: margin))
            x += width + (index < children.count - 1 ? margin : 0)
        }
        return result
    }

    private static func splitVertical(_ children: [TileNode], in bounds: CGRect, margin: CGFloat) -> [SlotFrame] {
        guard !children.isEmpty else { return [] }
        let totalWeight = children.map(\.weight).reduce(0, +)
        guard totalWeight > 0 else { return [] }

        let gaps = CGFloat(max(children.count - 1, 0)) * margin
        let usable = max(bounds.height - gaps, 0)
        // Start at the top (maxY) so the first child appears visually on top.
        var top = bounds.maxY
        var result: [SlotFrame] = []

        for (index, child) in children.enumerated() {
            let height = usable * CGFloat(child.weight / totalWeight)
            top -= height
            let childBounds = CGRect(x: bounds.minX, y: top, width: bounds.width, height: height)
            result.append(contentsOf: layoutNode(child, in: childBounds, margin: margin))
            if index < children.count - 1 {
                top -= margin
            }
        }
        return result
    }
}
