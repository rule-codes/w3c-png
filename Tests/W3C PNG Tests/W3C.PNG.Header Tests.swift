import Byte
import CRC
import Testing

@testable import W3C_PNG

enum `W3C PNG Header Tests` {}

extension `W3C PNG Header Tests` {

    fileprivate static func datastream(
        type: [UInt8] = [0x49, 0x48, 0x44, 0x52],
        data: [UInt8]
    ) -> [Byte] {
        let body = (type + data).map(Byte.init(bitPattern:))
        let crc = CRC<UInt32>.checksum(body, .v42)
        let length = UInt32(data.count)
        var bytes: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        bytes += [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: length >> $0) }
        var result = bytes.map(Byte.init(bitPattern:))
        result += body
        result += [24, 16, 8, 0].map { Byte(bitPattern: UInt8(truncatingIfNeeded: crc >> $0)) }
        return result
    }

    fileprivate static func ihdr(
        width: UInt32 = 1,
        height: UInt32 = 1,
        bitDepth: UInt8 = 8,
        colorType: UInt8 = 0,
        compression: UInt8 = 0,
        filter: UInt8 = 0,
        interlace: UInt8 = 0
    ) -> [UInt8] {
        [width, height].flatMap { value in [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: value >> $0) } }
            + [bitDepth, colorType, compression, filter, interlace]
    }

    @Suite
    struct `Valid headers` {
        @Test(arguments: [
            (UInt8(0), UInt8(1)), (0, 2), (0, 4), (0, 8), (0, 16),
            (2, 8), (2, 16),
            (3, 1), (3, 2), (3, 4), (3, 8),
            (4, 8), (4, 16),
            (6, 8), (6, 16),
        ])
        func `every color type and bit depth the standard pairs reads back`(colorType: UInt8, bitDepth: UInt8) throws {
            let bytes = datastream(data: ihdr(width: 640, height: 480, bitDepth: bitDepth, colorType: colorType))
            let header = try W3C.PNG.Header(parsing: bytes)
            #expect(header.width == 640)
            #expect(header.height == 480)
            #expect(header.bitDepth == Int(bitDepth))
            #expect(header.colorType.rawValue == colorType)
        }

        @Test
        func `the largest width and height read without any image data present`() throws {
            let bytes = datastream(data: ihdr(width: 0x7FFF_FFFF, height: 0x7FFF_FFFF, bitDepth: 16, colorType: 6))
            #expect(bytes.count == W3C.PNG.Header.byteCount)
            let header = try W3C.PNG.Header(parsing: bytes)
            #expect(header.width == 2_147_483_647)
            #expect(header.height == 2_147_483_647)
        }

        @Test
        func `an interlaced header reads`() throws {
            let header = try W3C.PNG.Header(parsing: datastream(data: ihdr(width: 3, height: 5, interlace: 1)))
            #expect(header.width == 3)
            #expect(header.height == 5)
            #expect(header.bitDepth == 8)
            #expect(header.colorType == .grayscale)
            #expect(header.interlacing == .adam7)
        }

        @Test
        func `bytes after the IHDR chunk are not read`() throws {
            let garbage = [Byte](repeating: Byte(bitPattern: 0xFF), count: 64)
            let header = try W3C.PNG.Header(parsing: datastream(data: ihdr(width: 7, height: 9)) + garbage)
            #expect(header.width == 7)
            #expect(header.height == 9)
        }

        @Test
        func `the header agrees with the image that parse decodes`() throws {
            let image = try W3C.PNG.Image(
                width: 3,
                height: 2,
                colorType: .rgb,
                bitDepth: 8,
                rawPixels: [Byte](repeating: Byte(bitPattern: 0x40), count: 18)
            )
            let bytes = W3C.PNG.serialize(image)
            let header = try W3C.PNG.Header(parsing: bytes)
            let parsed = try W3C.PNG.parse(bytes)
            #expect(header.width == parsed.width)
            #expect(header.height == parsed.height)
            #expect(header.bitDepth == parsed.bitDepth)
            #expect(header.colorType == parsed.colorType)
            #expect(try W3C.PNG.Header(parsing: Array(bytes.prefix(W3C.PNG.Header.byteCount))) == header)
        }
    }

    @Suite
    struct `Wrong signature` {
        @Test(arguments: 0..<8)
        func `a changed signature byte throws invalidSignature`(index: Int) {
            var bytes = datastream(data: ihdr())
            bytes[index] = Byte(bitPattern: bytes[index].underlying ^ 0x01)
            #expect(throws: W3C.PNG.ParseError.invalidSignature) { try W3C.PNG.Header(parsing: bytes) }
        }

        @Test(arguments: 0..<8)
        func `data shorter than the signature throws invalidSignature`(count: Int) {
            let bytes = Array(datastream(data: ihdr()).prefix(count))
            #expect(throws: W3C.PNG.ParseError.invalidSignature) { try W3C.PNG.Header(parsing: bytes) }
        }

        @Test
        func `a JPEG start throws invalidSignature`() {
            let bytes = ([0xFF, 0xD8, 0xFF, 0xE0] + [UInt8](repeating: 0, count: 40)).map(Byte.init(bitPattern:))
            #expect(throws: W3C.PNG.ParseError.invalidSignature) { try W3C.PNG.Header(parsing: bytes) }
        }
    }

    @Suite
    struct `Truncated or malformed IHDR` {
        @Test(arguments: 8..<33)
        func `data cut off inside the IHDR chunk throws invalidIHDR`(count: Int) {
            let bytes = Array(datastream(data: ihdr()).prefix(count))
            #expect(throws: W3C.PNG.ParseError.invalidIHDR) { try W3C.PNG.Header(parsing: bytes) }
        }

        @Test
        func `a first chunk that is not IHDR throws missingIHDR`() {
            let bytes = datastream(type: [0x49, 0x44, 0x41, 0x54], data: ihdr())
            #expect(throws: W3C.PNG.ParseError.missingIHDR) { try W3C.PNG.Header(parsing: bytes) }
        }

        @Test
        func `sixteen bytes are enough to see that the first chunk is not IHDR`() {
            let bytes = Array(datastream(type: [0x49, 0x44, 0x41, 0x54], data: ihdr()).prefix(16))
            #expect(throws: W3C.PNG.ParseError.missingIHDR) { try W3C.PNG.Header(parsing: bytes) }
        }

        @Test(arguments: [0, 12, 14])
        func `an IHDR length other than 13 throws invalidIHDR`(length: Int) {
            let data = Array((ihdr() + [0, 0, 0]).prefix(length))
            let bytes = datastream(data: data) + [Byte](repeating: Byte(bitPattern: 0), count: 16)
            #expect(throws: W3C.PNG.ParseError.invalidIHDR) { try W3C.PNG.Header(parsing: bytes) }
        }

        @Test(arguments: 16..<33)
        func `a flipped bit in the IHDR data or CRC throws crcMismatch`(index: Int) {
            var bytes = datastream(data: ihdr())
            bytes[index] = Byte(bitPattern: bytes[index].underlying ^ 0x01)
            #expect(throws: W3C.PNG.ParseError.crcMismatch) { try W3C.PNG.Header(parsing: bytes) }
        }

        @Test(arguments: [(UInt32(0), UInt32(1)), (1, 0), (0x8000_0000, 1), (1, 0xFFFF_FFFF)])
        func `a width or height outside 1 to 2^31 minus 1 throws invalidIHDR`(width: UInt32, height: UInt32) {
            let bytes = datastream(data: ihdr(width: width, height: height))
            #expect(throws: W3C.PNG.ParseError.invalidIHDR) { try W3C.PNG.Header(parsing: bytes) }
        }

        @Test(arguments: [UInt8(1), 5, 7, 255])
        func `an undefined color type throws unsupportedColorType`(colorType: UInt8) {
            let bytes = datastream(data: ihdr(colorType: colorType))
            #expect(throws: W3C.PNG.ParseError.unsupportedColorType(Byte(bitPattern: colorType))) {
                try W3C.PNG.Header(parsing: bytes)
            }
        }

        @Test(arguments: [(UInt8(0), UInt8(3)), (2, 4), (3, 16), (4, 1), (6, 0)])
        func `a bit depth the color type does not allow throws unsupportedBitDepth`(colorType: UInt8, bitDepth: UInt8) {
            let bytes = datastream(data: ihdr(bitDepth: bitDepth, colorType: colorType))
            #expect(throws: W3C.PNG.ParseError.unsupportedBitDepth(Int(bitDepth))) {
                try W3C.PNG.Header(parsing: bytes)
            }
        }

        @Test(arguments: [(UInt8(1), UInt8(0), UInt8(0)), (0, 1, 0), (0, 0, 2)])
        func `an undefined compression, filter or interlace method throws invalidIHDR`(
            compression: UInt8,
            filter: UInt8,
            interlace: UInt8
        ) {
            let bytes = datastream(data: ihdr(compression: compression, filter: filter, interlace: interlace))
            #expect(throws: W3C.PNG.ParseError.invalidIHDR) { try W3C.PNG.Header(parsing: bytes) }
        }
    }
}
