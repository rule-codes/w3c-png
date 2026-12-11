public import Byte
public import W3C

extension W3C.PNG {

    public struct Header: Sendable, Hashable {

        public let width: Int

        public let height: Int

        public let bitDepth: Int

        public let colorType: ColorType
    }
}

extension W3C.PNG.Header {

    public static let byteCount = 33
}

extension W3C.PNG.Header {

    public init(parsing data: [Byte]) throws(W3C.PNG.ParseError) {
        guard data.count >= 8, data[0..<8].elementsEqual(W3C.PNG.signature) else {
            throw .invalidSignature
        }

        guard data.count >= 16 else {
            throw .invalidIHDR
        }

        guard data[12..<16].elementsEqual(Self.chunkType) else {
            throw .missingIHDR
        }

        guard W3C.PNG.readUInt32BE(data, at: 8) == 13, data.count >= Self.byteCount else {
            throw .invalidIHDR
        }

        guard W3C.PNG.CRC.checksum(data[12..<29]) == W3C.PNG.readUInt32BE(data, at: 29) else {
            throw .crcMismatch
        }

        let ihdr = try W3C.PNG.parseIHDR(Array(data[16..<29]))
        self.init(width: ihdr.width, height: ihdr.height, bitDepth: ihdr.bitDepth, colorType: ihdr.colorType)
    }
}

extension W3C.PNG.Header {

    private static let chunkType: [Byte] = [0x49, 0x48, 0x44, 0x52].map(Byte.init(bitPattern:))
}
