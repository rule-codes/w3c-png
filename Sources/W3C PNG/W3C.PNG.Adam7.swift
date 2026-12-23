internal import Byte
import W3C

extension W3C.PNG {

    struct Adam7 {

        let xStart: Int

        let yStart: Int

        let xStep: Int

        let yStep: Int
    }
}

extension W3C.PNG.Adam7 {

    static let passes: [Self] = [
        Self(xStart: 0, yStart: 0, xStep: 8, yStep: 8),
        Self(xStart: 4, yStart: 0, xStep: 8, yStep: 8),
        Self(xStart: 0, yStart: 4, xStep: 4, yStep: 8),
        Self(xStart: 2, yStart: 0, xStep: 4, yStep: 4),
        Self(xStart: 0, yStart: 2, xStep: 2, yStep: 4),
        Self(xStart: 1, yStart: 0, xStep: 2, yStep: 2),
        Self(xStart: 0, yStart: 1, xStep: 1, yStep: 2),
    ]

    func extent(width: Int, height: Int) -> (width: Int, height: Int)? {
        guard width > xStart, height > yStart else { return nil }
        return ((width - xStart + xStep - 1) / xStep, (height - yStart + yStep - 1) / yStep)
    }
}

extension W3C.PNG.Adam7 {

    func extract(from image: W3C.PNG.Image) -> (pixels: [Byte], scanline: Int)? {
        guard let extent = extent(width: image.width, height: image.height) else { return nil }
        let bitsPerPixel = image.colorType.channels * image.bitDepth
        let scanline = (extent.width * bitsPerPixel + 7) / 8
        let row = image.scanlineByteCount
        var pixels = [Byte](repeating: Byte(0), count: extent.height * scanline)
        for y in 0..<extent.height {
            for x in 0..<extent.width {
                Self.copy(
                    from: image.rawPixels,
                    at: (yStart + y * yStep) * row,
                    index: xStart + x * xStep,
                    to: &pixels,
                    at: y * scanline,
                    index: x,
                    bitsPerPixel: bitsPerPixel
                )
            }
        }
        return (pixels, scanline)
    }

    static func copy(
        from source: [Byte],
        at sourceRow: Int,
        index sourceIndex: Int,
        to target: inout [Byte],
        at targetRow: Int,
        index targetIndex: Int,
        bitsPerPixel: Int
    ) {
        if bitsPerPixel >= 8 {
            let bytesPerPixel = bitsPerPixel / 8
            let sourceStart = sourceRow + sourceIndex * bytesPerPixel
            let targetStart = targetRow + targetIndex * bytesPerPixel
            for offset in 0..<bytesPerPixel {
                target[targetStart + offset] = source[sourceStart + offset]
            }
        } else {
            let mask = UInt8((1 << bitsPerPixel) - 1)
            let sourceBit = sourceIndex * bitsPerPixel
            let sourceShift = 8 - bitsPerPixel - sourceBit % 8
            let value = (source[sourceRow + sourceBit / 8].underlying >> sourceShift) & mask
            let targetBit = targetIndex * bitsPerPixel
            let targetShift = 8 - bitsPerPixel - targetBit % 8
            let targetByte = targetRow + targetBit / 8
            target[targetByte] = Byte(target[targetByte].underlying | (value << targetShift))
        }
    }
}
