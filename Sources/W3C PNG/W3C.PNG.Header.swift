public import Byte
import CRC
public import W3C

extension W3C.PNG {

    public struct Header: Sendable, Hashable {

        let layout: Layout

        public let interlacing: Interlacing
    }
}

extension W3C.PNG.Header {

    public static var byteCount: Int { 33 }

    public var width: Int { layout.size.width }

    public var height: Int { layout.size.height }

    public var bitDepth: Int { layout.bitDepth.count }

    public var colorType: W3C.PNG.ColorType { layout.colorType }
}

extension W3C.PNG.Header {

    public init(parsing data: [Byte]) throws(W3C.PNG.ParseError) {
        guard data.starts(with: W3C.PNG.signature) else {
            throw .invalidSignature
        }

        let chunk = data.prefix(Self.byteCount).dropFirst(W3C.PNG.signature.count)
        guard chunk.count >= 8 else {
            throw .invalidIHDR
        }

        guard W3C.PNG.unsigned(chunk.dropFirst(4).prefix(4)) == W3C.PNG.Chunk.Kind.ihdr.code else {
            throw .missingIHDR
        }

        guard W3C.PNG.unsigned(chunk.prefix(4)) == 13, data.count >= Self.byteCount else {
            throw .invalidIHDR
        }

        guard CRC<UInt32>.checksum(chunk.dropFirst(4).dropLast(4), .v42) == W3C.PNG.unsigned(chunk.suffix(4)) else {
            throw .crcMismatch
        }

        try self.init(chunk.dropFirst(8).dropLast(4))
    }

    init(_ data: ArraySlice<Byte>) throws(W3C.PNG.ParseError) {
        var fields = data.dropFirst(8)
        guard
            data.count == 13,
            let size = W3C.PNG.Size(
                columns: W3C.PNG.unsigned(data.prefix(4)),
                rows: W3C.PNG.unsigned(data.dropFirst(4).prefix(4))
            ),
            let depth = fields.popFirst(), let color = fields.popFirst()
        else { throw .invalidIHDR }

        guard let colorType = W3C.PNG.ColorType(rawValue: color.underlying) else {
            throw .unsupportedColorType(color)
        }
        guard let bitDepth = colorType.bitDepth(Int(depth.underlying)) else {
            throw .unsupportedBitDepth(Int(depth.underlying))
        }

        guard
            fields.starts(with: [Byte(0), Byte(0)]),
            let interlacing = fields.last.flatMap({ W3C.PNG.Interlacing(rawValue: $0.underlying) })
        else { throw .invalidIHDR }

        self.init(layout: W3C.PNG.Layout(size: size, colorType: colorType, bitDepth: bitDepth), interlacing: interlacing)
    }
}
