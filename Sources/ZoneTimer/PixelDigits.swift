import AppKit

enum PixelDigits {
    // Each row uses three bits, with the high bit on the left.
    private static let glyphs: [[UInt8]] = [
        [0b111, 0b101, 0b101, 0b101, 0b111],
        [0b010, 0b110, 0b010, 0b010, 0b111],
        [0b111, 0b001, 0b111, 0b100, 0b111],
        [0b111, 0b001, 0b111, 0b001, 0b111],
        [0b101, 0b101, 0b111, 0b001, 0b001],
        [0b111, 0b100, 0b111, 0b001, 0b111],
        [0b111, 0b100, 0b111, 0b101, 0b111],
        [0b111, 0b001, 0b001, 0b010, 0b010],
        [0b111, 0b101, 0b111, 0b101, 0b111],
        [0b111, 0b101, 0b111, 0b001, 0b111],
    ]

    static func image(for seconds: Int, flashing: Bool) -> NSImage {
        let minutes = seconds / 60
        let seconds = seconds % 60
        let digits = [minutes / 10, minutes % 10, seconds / 10, seconds % 10]
        let digitOffsets = [3, 13, 27, 37]

        let image = NSImage(size: NSSize(width: 48, height: 18), flipped: true) { bounds in
            let path = NSBezierPath()
            if flashing {
                path.appendRoundedRect(bounds, xRadius: 3, yRadius: 3)
                path.windingRule = .evenOdd
            }
            for (digit, offset) in zip(digits, digitOffsets) {
                for (row, pixels) in glyphs[digit].enumerated() {
                    for column in 0..<3 where pixels & (0b100 >> column) != 0 {
                        path.appendOval(in: NSRect(x: offset + column * 3, y: 2 + row * 3, width: 2, height: 2))
                    }
                }
            }
            path.appendOval(in: NSRect(x: 23, y: 5, width: 2, height: 2))
            path.appendOval(in: NSRect(x: 23, y: 11, width: 2, height: 2))
            NSColor.black.setFill()
            path.fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}
