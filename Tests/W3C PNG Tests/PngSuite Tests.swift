import Byte
import CRC
import Cardinal
import Foundation
import Raster
import Testing

@testable import W3C_PNG

enum `PngSuite Tests` {}

extension `PngSuite Tests` {
    @Suite
    struct Files {
        private static func folder() throws -> URL {
            try #require(Bundle.module.resourceURL).appendingPathComponent("Fixtures/PngSuite")
        }

        private static func bytes(_ path: String) throws -> [Byte] {
            try Data(contentsOf: folder().appendingPathComponent(path + ".png")).map { Byte($0) }
        }

        private static func references() throws -> [(name: String, checksum: UInt32)] {
            let text = String(decoding: try Data(contentsOf: folder().appendingPathComponent("pixels.txt")), as: UTF8.self)
            return try text.split(whereSeparator: \.isNewline).map { line in
                let fields = line.split(separator: " ")
                return (String(fields[0]), try #require(UInt32(fields[1], radix: 16)))
            }
        }

        private static func image(_ name: String) throws -> W3C.PNG.Image {
            try W3C.PNG.parse(bytes("Valid/" + name))
        }

        @Test
        func `Every valid file has the pixels of another decoder and reads back equal, interlaced or not`() throws {
            let references = try Self.references()
            #expect(references.count == 161)
            for (name, checksum) in references {
                let image = try Self.image(name)
                #expect(CRC<UInt32>.checksum(image.rawPixels, .v42) == checksum, "\(name)")
                for interlacing in W3C.PNG.Interlacing.allCases {
                    #expect(try W3C.PNG.parse(W3C.PNG.serialize(image, level: .fast, interlacing: interlacing)) == image, "\(name)")
                }
            }
        }

        @Test
        func `Every valid file goes to 16 bit pixels and back`() throws {
            for (name, _) in try Self.references() {
                let image = try Self.image(name)
                let pixels = try image.rgba(of: UInt16.self)
                let again = try W3C.PNG.Image(pixels, colorType: image.colorType, bitDepth: Cardinal(UInt(image.bitDepth)))
                #expect(try again.rgba(of: UInt16.self) == pixels, "\(name)")
            }
        }

        @Test
        func `Every invalid file is refused with its error`() throws {
            let expected: [(String, W3C.PNG.ParseError)] = [
                ("xc1n0g08", .unsupportedColorType(Byte(1))), ("xc9n2c08", .unsupportedColorType(Byte(9))),
                ("xcrn0g04", .invalidSignature), ("xcsn0g01", .crcMismatch), ("xd0n2c08", .unsupportedBitDepth(0)),
                ("xd3n2c08", .unsupportedBitDepth(3)), ("xd9n2c08", .unsupportedBitDepth(99)), ("xdtn0g01", .missingIDAT),
                ("xhdn0g08", .crcMismatch), ("xlfn0g04", .invalidSignature), ("xs1n0g01", .invalidSignature),
                ("xs2n0g01", .invalidSignature), ("xs4n0g01", .invalidSignature), ("xs7n0g01", .invalidSignature),
            ]
            for (name, error) in expected {
                let file = try Self.bytes("Invalid/" + name)
                #expect(throws: error, "\(name)") { try W3C.PNG.parse(file) }
            }
        }

        @Test
        func `The ancillary chunks of the suite hold what its description says`() throws {
            #expect(try Self.image("bgwn6a08").metadata.background == .rgb(red: 255, green: 255, blue: 255))
            #expect(try Self.image("tbbn3p08").metadata.transparency == .palette([Byte(0)]))
            #expect(try Self.image("ccwn2c08").metadata.chromaticities?.white == .init(x: 31270, y: 32900))
            #expect(try Self.image("cs3n2c16").metadata.significantBits == .rgb(red: 13, green: 13, blue: 13))
            #expect(try Self.image("cdun2c08").metadata.density == .init(x: 1000, y: 1000, unit: .metre))
            #expect(try Self.image("ch1n3p04").metadata.histogram?.frequencies.count == 15)
            #expect(try Self.image("ps1n0g08").metadata.suggestedPalettes.map(\.depth) == [.eight])
            #expect(try Self.image("ps2n0g08").metadata.suggestedPalettes.map(\.depth) == [.sixteen])
            #expect(try Self.image("cm9n0g04").metadata.modified == .init(year: 1999, month: 12, day: 31, hour: 23, minute: 59, second: 59))
            #expect(try Self.image("ct0n0g04").metadata.texts.isEmpty)
            #expect(try Self.image("ct1n0g04").metadata.texts.allSatisfy { $0.form == .latin && $0.compression == .none })
            #expect(try Self.image("ctzn0g04").metadata.texts.contains { $0.form == .latin && $0.compression == .zlib })
            #expect(try Self.image("ctfn0g04").metadata.texts.first?.form == .international(language: .init("fi"), keyword: "Otsikko"))
        }
    }
}
