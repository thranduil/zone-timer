import AppKit

enum PixelDigits {
    // Each digit row uses three bits, with the high bit on the left.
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

    private static let doneGlyphs: [[UInt8]] = [
        [0b1100, 0b1010, 0b1010, 0b1010, 0b1100], // D
        [0b1110, 0b1010, 0b1010, 0b1010, 0b1110], // O
        [0b1001, 0b1101, 0b1111, 0b1011, 0b1001], // N
        [0b1110, 0b1000, 0b1100, 0b1000, 0b1110], // E
    ]

    static func image(for reading: Countdown.Reading) -> NSImage {
        let displayGlyphs: [[UInt8]]
        let offsets: [Int]
        let glyphWidth: Int
        if reading.isFinished {
            displayGlyphs = doneGlyphs
            offsets = [3, 13, 23, 36]
            glyphWidth = 4
        } else {
            let minutes = reading.seconds / 60
            let seconds = reading.seconds % 60
            let digits = [minutes / 10, minutes % 10, seconds / 10, seconds % 10]
            displayGlyphs = digits.map { glyphs[$0] }
            offsets = [3, 13, 27, 37]
            glyphWidth = 3
        }

        let imageWidth = 48
        let visibleWidth = reading.doneRevealStep.map { imageWidth * $0 / Countdown.Reading.doneRevealStepCount }
            ?? imageWidth
        let image = NSImage(size: NSSize(width: imageWidth, height: 18), flipped: true) { _ in
            let path = NSBezierPath()
            let leftmostPixel: UInt8 = 1 << (glyphWidth - 1)
            for (glyph, offset) in zip(displayGlyphs, offsets) {
                for (row, pixels) in glyph.enumerated() {
                    for column in 0..<glyphWidth where pixels & (leftmostPixel >> column) != 0 {
                        let x = offset + column * 3
                        guard x < visibleWidth else { break }
                        path.appendOval(in: NSRect(x: x, y: 2 + row * 3, width: 2, height: 2))
                    }
                }
            }
            if !reading.isFinished {
                path.appendOval(in: NSRect(x: 23, y: 5, width: 2, height: 2))
                path.appendOval(in: NSRect(x: 23, y: 11, width: 2, height: 2))
            }
            NSColor.black.setFill()
            path.fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}
