import Byte
import CRC
import Testing

@testable import W3C_PNG

enum `W3C.PNG.Chunk Tests` {}

extension `W3C.PNG.Chunk Tests` {
    typealias Kind = W3C.PNG.Chunk.Kind

    static func chunk(_ kind: Kind, _ data: [UInt8] = []) -> W3C.PNG.Chunk {
        W3C.PNG.Chunk(checked: kind, data: [Byte](bitPatterns: data))
    }

    static func header(bitDepth: UInt8 = 8, colorType: W3C.PNG.ColorType = .grayscale) -> W3C.PNG.Chunk {
        chunk(.ihdr, [0, 0, 0, 1, 0, 0, 0, 1, bitDepth, colorType.rawValue, 0, 0, 0])
    }

    static func data(colorType: W3C.PNG.ColorType = .grayscale) -> W3C.PNG.Chunk {
        let scanline = [Byte](repeating: Byte(0), count: colorType.channels + 1)
        return W3C.PNG.Chunk(checked: .idat, data: IETF.RFC.`1950`.compress(scanline))
    }

    static func file(_ chunks: [W3C.PNG.Chunk]) -> [Byte] {
        var output: [Byte] = []
        W3C.PNG.serialize(chunks: chunks, into: &output)
        return output
    }

    static func error(_ chunks: [W3C.PNG.Chunk]) -> W3C.PNG.ParseError? {
        error(file(chunks))
    }

    static func error(_ file: [Byte]) -> W3C.PNG.ParseError? {
        do throws(W3C.PNG.ParseError) {
            _ = try W3C.PNG.parse(file)
            return nil
        } catch {
            return error
        }
    }
}

extension `W3C.PNG.Chunk Tests` {
    @Suite
    struct Kinds {
        @Test
        func `The case of each letter is a property`() throws {
            let kind = try #require(Kind("bLOb"))
            #expect(kind.isAncillary && !kind.isPrivate && !kind.isReserved && kind.isSafeToCopy)
            let other = try #require(Kind("PrIv"))
            #expect(!other.isAncillary && other.isPrivate && !other.isReserved && other.isSafeToCopy)
            #expect(try #require(Kind("abcD")).isReserved)
            #expect(!Kind.ihdr.isAncillary && !Kind.ihdr.isSafeToCopy)
        }

        @Test
        func `Every kind of the standard has its name`() {
            let names: [(Kind, String)] = [
                (.ihdr, "IHDR"), (.plte, "PLTE"), (.idat, "IDAT"), (.iend, "IEND"), (.tRNS, "tRNS"), (.cHRM, "cHRM"), (.gAMA, "gAMA"),
                (.iCCP, "iCCP"), (.sBIT, "sBIT"), (.sRGB, "sRGB"), (.cICP, "cICP"), (.bKGD, "bKGD"), (.hIST, "hIST"), (.pHYs, "pHYs"),
                (.sPLT, "sPLT"), (.eXIf, "eXIf"), (.tIME, "tIME"), (.tEXt, "tEXt"), (.zTXt, "zTXt"), (.iTXt, "iTXt"),
            ]
            for (kind, name) in names {
                #expect(kind.name == name)
                #expect(Kind(name) == kind)
            }
        }

        @Test(arguments: ["", "abc", "abcde", "ab1d", "ab d", "abc\u{e9}", "@bcd", "[bcd"])
        func `A name that is not four ASCII letters is no kind`(name: String) {
            #expect(Kind(name) == nil)
        }
    }
}

extension `W3C.PNG.Chunk Tests` {
    @Suite
    struct Datastream {
        typealias Tests = `W3C.PNG.Chunk Tests`

        @Test
        func `Chunks are written and read back as values`() throws {
            let custom = Tests.chunk(try #require(Kind("prVt")), [1, 2, 3])
            let chunks = [Tests.header(), custom, Tests.data(), Tests.chunk(.iend)]
            #expect(try W3C.PNG.chunks(Tests.file(chunks)) == chunks)
        }

        @Test
        func `A file cut off at any byte tells which part is missing`() {
            let chunks = [Tests.header(), Tests.data(), Tests.chunk(.iend)]
            let file = Tests.file(chunks)
            #expect(Tests.error(file) == nil)
            for count in file.indices {
                let expected: W3C.PNG.ParseError =
                    switch count {
                    case ..<8: .invalidSignature
                    case 8: .missingIHDR
                    case 33, file.count - 12: .missingIEND
                    default: .truncatedChunk
                    }
                #expect(Tests.error(Array(file.prefix(count))) == expected)
            }
        }

        @Test
        func `A length above two to the thirty-first minus one is invalid`() {
            var file = Tests.file([Tests.header(), Tests.data(), Tests.chunk(.iend)])
            file[33] = Byte(0x80)
            let length = 0x8000_0000 | W3C.PNG.unsigned(file[34..<37])
            #expect(Tests.error(file) == .invalidChunkLength(length))
        }

        @Test
        func `The largest length is valid, and its missing bytes are what is refused`() {
            var file = Tests.file([Tests.header(), Tests.chunk(.tEXt)])
            file.replaceSubrange(33..<37, with: [0x7F, 0xFF, 0xFF, 0xFF].map { Byte(UInt8($0)) })
            #expect(Tests.error(file) == .truncatedChunk)
            #expect(throws: W3C.PNG.ParseError.truncatedChunk) { try W3C.PNG.chunks(file) }
        }

        @Test
        func `An IHDR chunk of another length than thirteen is invalid`() {
            let short = W3C.PNG.Chunk(checked: .ihdr, data: Tests.header().data.dropLast())
            #expect(Tests.error([short, Tests.data(), Tests.chunk(.iend)]) == .invalidIHDR)
        }

        @Test
        func `Picture data that end too early, go on too long or name no filter are refused`() {
            let error = { (data: [Byte]) in
                Tests.error([Tests.header(), W3C.PNG.Chunk(checked: .idat, data: data), Tests.chunk(.iend)])
            }
            let data = Tests.data().data
            #expect(error(data) == nil)
            #expect(error(data.dropLast()) == .decompressionFailed)
            #expect(error(data + [Byte(0)]) == .decompressionFailed)
            #expect(error([Byte(1)] + data) == .decompressionFailed)
            #expect(error(IETF.RFC.`1950`.compress([Byte(5), Byte(0)])) == .invalidFilter(Byte(5)))
        }

        @Test
        func `A chunk type with a byte that is no letter is invalid`() {
            var output = Tests.file([Tests.header()])
            let body: [Byte] = [Byte](bitPatterns: [0x61, 0x62, 0x31, 0x64])
            output += [Byte](repeating: Byte(0), count: 4) + body
            let checksum = CRC<UInt32>.checksum(body, .v42)
            output += [24, 16, 8, 0].map { Byte(UInt8(truncatingIfNeeded: checksum >> $0)) }
            #expect(Tests.error(output) == .invalidChunkType(0x6162_3164))
        }

        @Test
        func `A byte after IEND is an error and so are data in it`() {
            let file = Tests.file([Tests.header(), Tests.data(), Tests.chunk(.iend)])
            #expect(Tests.error(file + [Byte(0)]) == .dataAfterIEND)
            #expect(Tests.error([Tests.header(), Tests.data(), Tests.chunk(.iend), Tests.chunk(.tEXt)]) == .dataAfterIEND)
            #expect(Tests.error([Tests.header(), Tests.data(), Tests.chunk(.iend, [0])]) == .invalidChunk(.iend))
        }
    }
}

extension `W3C.PNG.Chunk Tests` {
    @Suite
    struct Order {
        typealias Tests = `W3C.PNG.Chunk Tests`

        private static let valid: [(Kind, [UInt8])] = [
            (.cHRM, [UInt8](repeating: 0, count: 32)), (.gAMA, [0, 0, 0, 1]), (.iCCP, [0x61, 0, 0, 0x78, 1, 1, 0, 0, 0xFF, 0xFF, 0, 0, 0, 1]),
            (.sBIT, [8]), (.sRGB, [0]), (.cICP, [1, 13, 0, 1]), (.tRNS, [0, 0]), (.bKGD, [0, 0]), (.pHYs, [0, 0, 0, 1, 0, 0, 0, 1, 0]),
            (.sPLT, [0x61, 0, 8]), (.eXIf, [0x4D, 0x4D, 0, 0x2A]), (.tIME, [7, 0xEA, 12, 23, 21, 6, 0]), (.tEXt, [0x61, 0]),
            (.zTXt, [0x61, 0, 0, 0x78, 1, 1, 0, 0, 0xFF, 0xFF, 0, 0, 0, 1]), (.iTXt, [0x61, 0, 0, 0, 0, 0]),
        ]

        @Test
        func `Each chunk is read before the data, and after it only where the standard says so`() {
            for (kind, data) in Self.valid {
                let chunk = Tests.chunk(kind, data)
                #expect(Tests.error([Tests.header(), chunk, Tests.data(), Tests.chunk(.iend)]) == nil, "\(kind.name)")
                let late: W3C.PNG.ParseError? = [.tIME, .tEXt, .zTXt, .iTXt].contains(kind) ? nil : .misplacedChunk(kind)
                #expect(Tests.error([Tests.header(), Tests.data(), chunk, Tests.chunk(.iend)]) == late, "\(kind.name)")
            }
        }

        @Test
        func `Only suggested palettes and texts stand more than once`() {
            for (kind, data) in Self.valid {
                let chunk = Tests.chunk(kind, data)
                let expected: W3C.PNG.ParseError? =
                    switch kind {
                    case .tEXt, .zTXt, .iTXt: nil
                    case .sPLT: .invalidChunk(.sPLT)
                    default: .duplicateChunk(kind)
                    }
                #expect(Tests.error([Tests.header(), chunk, chunk, Tests.data(), Tests.chunk(.iend)]) == expected, "\(kind.name)")
            }
        }

        @Test
        func `Color chunks precede the palette`() {
            let header = Tests.header(colorType: .rgb)
            let palette = Tests.chunk(.plte, [0, 0, 0])
            let rest = [Tests.data(colorType: .rgb), Tests.chunk(.iend)]
            for (kind, data) in Self.valid where kind.placement == .beforePalette {
                let chunk = Tests.chunk(kind, kind == .sBIT ? [8, 8, 8] : data)
                #expect(Tests.error([header, chunk, palette] + rest) == nil, "\(kind.name)")
                #expect(Tests.error([header, palette, chunk] + rest) == .misplacedChunk(kind), "\(kind.name)")
            }
        }

        @Test
        func `Transparency, background and histogram follow the palette`() {
            let header = Tests.header(colorType: .indexed)
            let palette = Tests.chunk(.plte, [0, 0, 0])
            let rest = [Tests.data(), Tests.chunk(.iend)]
            for (kind, data) in [(Kind.tRNS, [UInt8(0)]), (.bKGD, [0]), (.hIST, [0, 1])] {
                let chunk = Tests.chunk(kind, data)
                #expect(Tests.error([header, palette, chunk] + rest) == nil, "\(kind.name)")
                #expect(Tests.error([header, chunk, palette] + rest) == .misplacedChunk(kind), "\(kind.name)")
            }
            let rgb = [Tests.header(colorType: .rgb), Tests.chunk(.tRNS, [0, 0, 0, 0, 0, 0]), palette, Tests.data(colorType: .rgb)]
            #expect(Tests.error(rgb + [Tests.chunk(.iend)]) == .misplacedChunk(.tRNS))
            #expect(Tests.error([Tests.header(), Tests.chunk(.hIST, [0, 1])] + rest) == .misplacedChunk(.hIST))
        }

        @Test
        func `Critical chunks stand in their order and number`() throws {
            let header = Tests.header()
            let data = Tests.data()
            let end = Tests.chunk(.iend)
            let palette = Tests.chunk(.plte, [0, 0, 0])
            let text = Tests.chunk(.tEXt, [0x61, 0])
            let rgb = Tests.header(colorType: .rgb)
            #expect(Tests.error([data, end]) == .missingIHDR)
            #expect(Tests.error([header, header, data, end]) == .duplicateChunk(.ihdr))
            #expect(Tests.error([header, end]) == .missingIDAT)
            #expect(Tests.error([header, data]) == .missingIEND)
            #expect(Tests.error([header, data, text, data, end]) == .misplacedChunk(.idat))
            #expect(Tests.error([rgb, palette, palette, data, end]) == .duplicateChunk(.plte))
            #expect(Tests.error([rgb, data, palette, end]) == .misplacedChunk(.plte))
            #expect(Tests.error([Tests.header(colorType: .indexed), data, end]) == .missingPalette)
            #expect(Tests.error([rgb, Tests.chunk(.plte, [0, 0]), data, end]) == .invalidPalette)
            let critical = try #require(Kind("NEWx"))
            #expect(Tests.error([header, Tests.chunk(critical), data, end]) == .unknownCriticalChunk(critical))
        }

        @Test
        func `Image data may be split over consecutive chunks, empty ones included`() throws {
            let bytes = Tests.data().data
            let parts = [[], Array(bytes.prefix(1)), [], Array(bytes.dropFirst())].map { W3C.PNG.Chunk(checked: .idat, data: $0) }
            let image = try W3C.PNG.parse(Tests.file([Tests.header()] + parts + [Tests.chunk(.iend)]))
            #expect(image.rawPixels == [Byte(0)])
        }
    }
}
