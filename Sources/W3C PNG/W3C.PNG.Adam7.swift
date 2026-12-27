internal import Byte
import W3C

extension W3C.PNG {

    struct Adam7 {

        let xStart: UInt32

        let yStart: UInt32

        private let xShift: UInt32

        private let yShift: UInt32
    }
}

extension W3C.PNG.Adam7 {

    static let whole = Self(xStart: 0, yStart: 0, xShift: 0, yShift: 0)

    static let passes: [Self] = [
        Self(xStart: 0, yStart: 0, xShift: 3, yShift: 3),
        Self(xStart: 4, yStart: 0, xShift: 3, yShift: 3),
        Self(xStart: 0, yStart: 4, xShift: 2, yShift: 3),
        Self(xStart: 2, yStart: 0, xShift: 2, yShift: 2),
        Self(xStart: 0, yStart: 2, xShift: 1, yShift: 2),
        Self(xStart: 1, yStart: 0, xShift: 1, yShift: 1),
        Self(xStart: 0, yStart: 1, xShift: 0, yShift: 1),
    ]

    var xStep: Int { 1 << xShift }

    func column(_ x: Int) -> Int { x &<< Int(xShift) &+ Int(xStart) }

    func row(_ y: Int) -> Int { y &<< Int(yShift) &+ Int(yStart) }

    func size(of image: W3C.PNG.Size) -> W3C.PNG.Size? {
        guard image.columns > xStart, image.rows > yStart else { return nil }
        return W3C.PNG.Size(
            columns: (image.columns &- xStart &- 1) >> xShift &+ 1,
            rows: (image.rows &- yStart &- 1) >> yShift &+ 1
        )
    }
}

extension W3C.PNG.Adam7 {

    func extract(from image: W3C.PNG.Image) -> (pixels: [Byte], size: W3C.PNG.Size)? {
        guard let size = size(of: image.layout.size) else { return nil }
        let bitsPerPixel = image.layout.bitsPerPixel
        let scanline = image.layout.scanlineByteCount(size)
        let row = image.scanlineByteCount
        var pixels = [Byte](repeating: Byte(0), count: size.height &* scanline)
        for y in 0..<size.height {
            for x in 0..<size.width {
                Self.copy(
                    from: image.rawPixels,
                    at: self.row(y) &* row,
                    index: column(x),
                    to: &pixels,
                    at: y &* scanline,
                    index: x,
                    bitsPerPixel: bitsPerPixel
                )
            }
        }
        return (pixels, size)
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
            let sourceStart = sourceRow &+ sourceIndex &* bytesPerPixel
            let targetStart = targetRow &+ targetIndex &* bytesPerPixel
            for offset in 0..<bytesPerPixel {
                target[targetStart &+ offset] = source[sourceStart &+ offset]
            }
        } else {
            let sourceBit = sourceIndex &* bitsPerPixel
            let targetBit = targetIndex &* bitsPerPixel
            let sourceByte = sourceRow &+ sourceBit &>> 3
            let targetByte = targetRow &+ targetBit &>> 3
            let mask = UInt8.max >> (8 &- bitsPerPixel)
            let value = (source[sourceByte].underlying &>> UInt8(truncatingIfNeeded: 8 &- bitsPerPixel &- sourceBit & 7)) & mask
            target[targetByte] = Byte(target[targetByte].underlying | value &<< UInt8(truncatingIfNeeded: 8 &- bitsPerPixel &- targetBit & 7))
        }
    }
}
