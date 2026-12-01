public import Byte
public import W3C

extension W3C.PNG {

    /// The image description in a PNG datastream's IHDR chunk, read without decoding the image.
    public struct Header: Sendable, Hashable {

        public let width: Int

        public let height: Int

        public let bitDepth: Int

        public let colorType: ColorType
    }
}

extension W3C.PNG.Header {

    /// The number of bytes from the start of a PNG datastream that `init(parsing:)` reads:
    /// the 8-byte signature and the 25-byte IHDR chunk.
    public static let byteCount = 33
}

extension W3C.PNG.Header {

    /// Reads the signature and the IHDR chunk at the start of `data`, and nothing after them.
    ///
    /// Only the first `byteCount` bytes are read, so a prefix of a file is enough. The IHDR
    /// chunk must be the first chunk, hold exactly 13 bytes and carry a correct CRC, and its
    /// fields must be ones `W3C.PNG.parse(_:)` accepts.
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
