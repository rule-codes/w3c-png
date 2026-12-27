internal import Cardinal
import W3C

extension W3C.PNG {

    struct Layout: Sendable, Hashable {

        let size: Size

        let colorType: ColorType

        let bitDepth: BitDepth
    }
}

extension W3C.PNG.Layout {

    init(
        width: Cardinal,
        height: Cardinal,
        colorType: W3C.PNG.ColorType,
        bitDepth: Cardinal
    ) throws(W3C.PNG.Image.Error) {
        guard
            let columns = Int(exactly: width).flatMap(UInt32.init(exactly:)),
            let rows = Int(exactly: height).flatMap(UInt32.init(exactly:)),
            let size = W3C.PNG.Size(columns: columns, rows: rows)
        else { throw .dimensions }
        guard let bitDepth = Int(exactly: bitDepth).flatMap(colorType.bitDepth) else { throw .bitDepth }
        self.init(size: size, colorType: colorType, bitDepth: bitDepth)
    }

    func fits(palette: [W3C.PNG.PaletteEntry]?) -> Bool {
        switch colorType {
        case .grayscale, .grayscaleAlpha: palette == nil
        case .rgb, .rgba: palette.map { (1...256).contains($0.count) } != false
        case .indexed: palette.map { !$0.isEmpty && $0.count <= Int(bitDepth.maximum) + 1 } == true
        }
    }

    var samplesPerRow: Int { size.width * colorType.channels }

    var bitsPerPixel: Int { colorType.channels * bitDepth.count }

    var bytesPerPixel: Int { (bitsPerPixel + 7) / 8 }

    var scanlineByteCount: Int { scanlineByteCount(size) }

    func scanlineByteCount(_ size: W3C.PNG.Size) -> Int {
        (size.width * bitsPerPixel + 7) / 8
    }

    func rowLength(_ size: W3C.PNG.Size) -> UInt64 {
        (UInt64(size.columns) * UInt64(bitDepth.rawValue) * UInt64(colorType.channelCount) + 7) / 8
    }

    var byteCount: Int? {
        let bytes = rowLength(size).multipliedReportingOverflow(by: UInt64(size.rows))
        return bytes.overflow ? nil : Int(exactly: bytes.partialValue)
    }
}
