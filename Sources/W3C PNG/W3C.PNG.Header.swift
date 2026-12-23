public import Byte
import CRC
public import W3C

extension W3C.PNG {

    public struct Header: Sendable, Hashable {

        public let width: Int

        public let height: Int

        public let bitDepth: Int

        public let colorType: ColorType

        public let interlacing: Interlacing
    }
}

extension W3C.PNG.Header {

    public static let byteCount = 33
}

extension W3C.PNG.Header {

    public init(parsing data: [Byte]) throws(W3C.PNG.ParseError) {
        guard data.starts(with: W3C.PNG.signature) else {
            throw .invalidSignature
        }

        guard data.count >= 16 else {
            throw .invalidIHDR
        }

        guard W3C.PNG.unsigned(data[12..<16]) == W3C.PNG.Chunk.Kind.ihdr.code else {
            throw .missingIHDR
        }

        guard W3C.PNG.unsigned(data[8..<12]) == 13, data.count >= Self.byteCount else {
            throw .invalidIHDR
        }

        guard CRC<UInt32>.checksum(data[12..<29], .v42) == W3C.PNG.unsigned(data[29..<33]) else {
            throw .crcMismatch
        }

        try self.init(data[16..<29])
    }

    init(_ data: ArraySlice<Byte>) throws(W3C.PNG.ParseError) {
        guard data.count == 13 else { throw .invalidIHDR }

        let base = data.startIndex
        let width = W3C.PNG.unsigned(data[base..<(base + 4)])
        let height = W3C.PNG.unsigned(data[(base + 4)..<(base + 8)])
        let dimensions = 1...UInt32(Int32.max)
        guard dimensions.contains(width), dimensions.contains(height) else { throw .invalidIHDR }

        guard let colorType = W3C.PNG.ColorType(rawValue: data[base + 9].underlying) else {
            throw .unsupportedColorType(data[base + 9])
        }
        let bitDepth = Int(data[base + 8].underlying)
        guard colorType.bitDepths.contains(bitDepth) else { throw .unsupportedBitDepth(bitDepth) }

        guard
            data[base + 10] == Byte(0), data[base + 11] == Byte(0),
            let interlacing = W3C.PNG.Interlacing(rawValue: data[base + 12].underlying)
        else { throw .invalidIHDR }

        self.init(width: Int(width), height: Int(height), bitDepth: bitDepth, colorType: colorType, interlacing: interlacing)
    }
}
