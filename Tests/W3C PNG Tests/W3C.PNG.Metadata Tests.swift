import Byte
import Testing

@testable import W3C_PNG

enum `W3C.PNG.Metadata Tests` {}

extension `W3C.PNG.Metadata Tests` {
    typealias Kind = W3C.PNG.Chunk.Kind
    typealias Chunks = `W3C.PNG.Chunk Tests`

    static func stored(_ bytes: [UInt8]) -> [UInt8] {
        IETF.RFC.`1950`.compress([Byte](bitPatterns: bytes), level: .none).map(\.underlying)
    }

    static func file(
        _ kind: Kind,
        _ data: [UInt8],
        colorType: W3C.PNG.ColorType,
        bitDepth: UInt8 = 8,
        entries: Int? = nil
    ) -> [Byte] {
        let palette = entries.map { [Chunks.chunk(.plte, [UInt8](repeating: 7, count: $0 * 3))] } ?? []
        let chunk = [Chunks.chunk(kind, data)]
        let leading = kind.placement == .beforePalette ? chunk + palette : palette + chunk
        let scanline = [Byte](repeating: Byte(0), count: (colorType.channels * Int(bitDepth) + 7) / 8 + 1)
        let image = W3C.PNG.Chunk(checked: .idat, data: IETF.RFC.`1950`.compress(scanline))
        return Chunks.file([Chunks.header(bitDepth: bitDepth, colorType: colorType)] + leading + [image, Chunks.chunk(.iend)])
    }

    static func expect<Value: Equatable>(
        _ kind: Kind,
        _ data: [UInt8],
        colorType: W3C.PNG.ColorType = .grayscale,
        bitDepth: UInt8 = 8,
        entries: Int? = nil,
        reads path: KeyPath<W3C.PNG.Metadata, Value>,
        as value: Value
    ) throws {
        let image = try W3C.PNG.parse(file(kind, data, colorType: colorType, bitDepth: bitDepth, entries: entries))
        #expect(image.metadata[keyPath: path] == value)
        let written = W3C.PNG.serialize(image, level: .none)
        #expect(try W3C.PNG.chunks(written).first { $0.kind == kind }?.data.map(\.underlying) == data)
        #expect(try W3C.PNG.parse(written) == image)
    }

    static func refuses(
        _ kind: Kind,
        _ malformed: [[UInt8]],
        colorType: W3C.PNG.ColorType = .grayscale,
        bitDepth: UInt8 = 8,
        entries: Int? = nil
    ) {
        for data in malformed {
            let file = file(kind, data, colorType: colorType, bitDepth: bitDepth, entries: entries)
            #expect(Chunks.error(file) == .invalidChunk(kind), "\(kind.name) \(data)")
        }
    }

    static func keyword(_ string: String) throws -> W3C.PNG.Keyword {
        try #require(W3C.PNG.Keyword(string))
    }
}

extension `W3C.PNG.Metadata Tests` {
    @Suite
    struct Samples {
        typealias Tests = `W3C.PNG.Metadata Tests`

        @Test
        func `tRNS holds a gray, a color or an alpha for each palette entry`() throws {
            try Tests.expect(.tRNS, [0, 200], reads: \.transparency, as: .gray(200))
            try Tests.expect(.tRNS, [1, 2, 3, 4, 5, 6], colorType: .rgb, bitDepth: 16, reads: \.transparency, as: .rgb(red: 258, green: 772, blue: 1286))
            try Tests.expect(.tRNS, [0, 128], colorType: .indexed, entries: 3, reads: \.transparency, as: .palette([Byte(0), Byte(128)]))
            Tests.refuses(.tRNS, [[], [0], [0, 0, 0]])
            Tests.refuses(.tRNS, [[0, 0], [0, 0, 0, 0, 0, 0, 0]], colorType: .rgb)
            Tests.refuses(.tRNS, [[], [0, 0, 0]], colorType: .indexed, entries: 2)
            Tests.refuses(.tRNS, [[0, 0]], colorType: .grayscaleAlpha)
            Tests.refuses(.tRNS, [[0, 0, 0, 0, 0, 0]], colorType: .rgba)
        }

        @Test
        func `The bits of tRNS and bKGD above the bit depth are masked`() throws {
            let transparent = try W3C.PNG.parse(Tests.file(.tRNS, [0xFF, 0xF5], colorType: .grayscale, bitDepth: 2))
            #expect(transparent.metadata.transparency == .gray(1))
            let background = try W3C.PNG.parse(Tests.file(.bKGD, [1, 2, 3, 4, 5, 6], colorType: .rgb))
            #expect(background.metadata.background == .rgb(red: 2, green: 4, blue: 6))
        }

        @Test
        func `bKGD holds a gray, a color or a palette index`() throws {
            try Tests.expect(.bKGD, [0, 9], reads: \.background, as: .gray(9))
            try Tests.expect(.bKGD, [2, 1], colorType: .grayscaleAlpha, bitDepth: 16, reads: \.background, as: .gray(513))
            try Tests.expect(.bKGD, [0, 1, 0, 2, 0, 3], colorType: .rgba, reads: \.background, as: .rgb(red: 1, green: 2, blue: 3))
            try Tests.expect(.bKGD, [1], colorType: .indexed, entries: 2, reads: \.background, as: .index(1))
            Tests.refuses(.bKGD, [[], [0], [0, 0, 0]])
            Tests.refuses(.bKGD, [[0, 0]], colorType: .rgb)
            Tests.refuses(.bKGD, [[2], [0, 0], []], colorType: .indexed, entries: 2)
        }

        @Test
        func `sBIT holds a depth for each channel, at most the sample depth`() throws {
            try Tests.expect(.sBIT, [5], reads: \.significantBits, as: .gray(5))
            try Tests.expect(.sBIT, [5, 6, 5], colorType: .rgb, reads: \.significantBits, as: .rgb(red: 5, green: 6, blue: 5))
            try Tests.expect(.sBIT, [8, 7, 6], colorType: .indexed, bitDepth: 1, entries: 2, reads: \.significantBits, as: .rgb(red: 8, green: 7, blue: 6))
            try Tests.expect(.sBIT, [12, 16], colorType: .grayscaleAlpha, bitDepth: 16, reads: \.significantBits, as: .grayAlpha(gray: 12, alpha: 16))
            try Tests.expect(.sBIT, [1, 2, 3, 4], colorType: .rgba, reads: \.significantBits, as: .rgba(red: 1, green: 2, blue: 3, alpha: 4))
            Tests.refuses(.sBIT, [[], [0], [9], [8, 8], [8, 8, 8, 8, 8]])
            Tests.refuses(.sBIT, [[8], [8, 8, 9], [8, 0, 8]], colorType: .rgb)
        }

        @Test
        func `hIST holds a frequency for each palette entry`() throws {
            try Tests.expect(.hIST, [0, 1, 2, 0], colorType: .indexed, entries: 2, reads: \.histogram, as: .init(frequencies: [1, 512]))
            Tests.refuses(.hIST, [[], [0], [0, 1], [0, 1, 0, 1, 0, 1]], colorType: .indexed, entries: 2)
        }

        @Test
        func `sPLT holds a named palette of 8 or 16 bits in falling frequency`() throws {
            let small = try #require(
                W3C.PNG.SuggestedPalette(
                    name: Tests.keyword("a b"),
                    depth: .eight,
                    entries: [
                        .init(red: 1, green: 2, blue: 3, alpha: 4, frequency: 258), .init(red: 5, green: 6, blue: 7, alpha: 8, frequency: 0),
                    ]
                )
            )
            try Tests.expect(.sPLT, [0x61, 0x20, 0x62, 0, 8, 1, 2, 3, 4, 1, 2, 5, 6, 7, 8, 0, 0], reads: \.suggestedPalettes, as: [small])
            let large = try #require(
                W3C.PNG.SuggestedPalette(
                    name: Tests.keyword("c"),
                    depth: .sixteen,
                    entries: [.init(red: 256, green: 1, blue: 2, alpha: 65535, frequency: 9)]
                )
            )
            try Tests.expect(.sPLT, [0x63, 0, 16, 1, 0, 0, 1, 0, 2, 0xFF, 0xFF, 0, 9], reads: \.suggestedPalettes, as: [large])
            Tests.refuses(
                .sPLT,
                [
                    [], [0, 8], [0x61], [0x61, 0], [0x61, 0, 4], [0x61, 0, 8, 1], [0x61, 0, 16, 1, 2, 3, 4, 5, 6],
                    [0x61, 0, 8, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 2],
                ]
            )
            let deep = W3C.PNG.SuggestedPalette.Entry(red: 256, green: 0, blue: 0, alpha: 0, frequency: 0)
            #expect(try W3C.PNG.SuggestedPalette(name: Tests.keyword("a"), depth: .eight, entries: [deep]) == nil)
        }
    }
}

extension `W3C.PNG.Metadata Tests` {
    @Suite
    struct Properties {
        typealias Tests = `W3C.PNG.Metadata Tests`

        @Test
        func `cHRM holds four points, negative ones too`() throws {
            let sRGB: [UInt8] = [
                0x00, 0x00, 0x7A, 0x26, 0x00, 0x00, 0x80, 0x84, 0x00, 0x00, 0xFA, 0x00, 0x00, 0x00, 0x80, 0xE8,
                0x00, 0x00, 0x75, 0x30, 0x00, 0x00, 0xEA, 0x60, 0x00, 0x00, 0x3A, 0x98, 0x00, 0x00, 0x17, 0x70,
            ]
            try Tests.expect(.cHRM, sRGB, reads: \.chromaticities, as: .sRGB)
            let negative = try W3C.PNG.parse(
                Tests.file(.cHRM, Array(sRGB.dropLast(4)) + [0xFF, 0xFF, 0xE1, 0xEC], colorType: .grayscale)
            )
            #expect(negative.metadata.chromaticities?.blue.y == -7700)
            Tests.refuses(.cHRM, [[], Array(sRGB.dropLast()), sRGB + [0]])
        }

        @Test
        func `iCCP holds a named profile`() throws {
            let profile = W3C.PNG.ICCProfile(name: try Tests.keyword("ICC"), bytes: [Byte(1), Byte(2), Byte(3)])
            try Tests.expect(.iCCP, [0x49, 0x43, 0x43, 0, 0] + Tests.stored([1, 2, 3]), reads: \.profile, as: profile)
            Tests.refuses(
                .iCCP,
                [
                    [], [0, 0] + Tests.stored([1]), [0x61, 0], [0x61, 0, 0], [0x61, 0, 1] + Tests.stored([1]),
                    [0x61, 0, 0] + Tests.stored([1]).dropLast(), [0x20, 0x61, 0, 0] + Tests.stored([1]),
                ]
            )
        }

        @Test
        func `pHYs holds the pixels per unit`() throws {
            let density = try #require(W3C.PNG.PixelDensity(x: 2835, y: 2834, unit: .metre))
            try Tests.expect(.pHYs, [0, 0, 0x0B, 0x13, 0, 0, 0x0B, 0x12, 1], reads: \.density, as: density)
            let ratio = try #require(W3C.PNG.PixelDensity(x: 2, y: 1, unit: .unknown))
            try Tests.expect(.pHYs, [0, 0, 0, 2, 0, 0, 0, 1, 0], reads: \.density, as: ratio)
            #expect(W3C.PNG.PixelDensity(x: UInt32(Int32.max), y: 1, unit: .metre)?.x == UInt32(Int32.max))
            Tests.refuses(.pHYs, [[], [0, 0, 0, 1, 0, 0, 0, 1], [0, 0, 0, 1, 0, 0, 0, 1, 2], [0x80, 0, 0, 0, 0, 0, 0, 1, 0]])
        }

        @Test
        func `tIME holds a moment, a leap second too`() throws {
            let time = try #require(W3C.PNG.Time(year: 2016, month: 12, day: 31, hour: 23, minute: 59, second: 60))
            try Tests.expect(.tIME, [7, 0xE0, 12, 31, 23, 59, 60], reads: \.modified, as: time)
            Tests.refuses(
                .tIME,
                [
                    [], [7, 0xE0, 12, 31, 23, 59], [7, 0xE0, 0, 1, 0, 0, 0], [7, 0xE0, 13, 1, 0, 0, 0], [7, 0xE0, 1, 0, 0, 0, 0],
                    [7, 0xE0, 1, 32, 0, 0, 0], [7, 0xE0, 1, 1, 24, 0, 0], [7, 0xE0, 1, 1, 0, 60, 0], [7, 0xE0, 1, 1, 0, 0, 61],
                ]
            )
        }

        @Test
        func `eXIf holds the bytes of a profile in either byte order`() throws {
            for bytes: [UInt8] in [[0x49, 0x49, 0x2A, 0, 1], [0x4D, 0x4D, 0, 0x2A]] {
                try Tests.expect(.eXIf, bytes, reads: \.exif?.bytes, as: bytes.map { Byte($0) })
            }
            Tests.refuses(.eXIf, [[], [0x4D, 0x4D, 0], [0x45, 0x78, 0x69, 0x66, 0, 0], [0x49, 0x49, 0, 0x2A]])
        }
    }
}

extension `W3C.PNG.Metadata Tests` {
    @Suite
    struct Texts {
        typealias Tests = `W3C.PNG.Metadata Tests`

        @Test
        func `tEXt holds Latin-1 text`() throws {
            let text = try #require(W3C.PNG.Text(keyword: Tests.keyword("Title"), string: "caf\u{e9}\n", form: .latin))
            try Tests.expect(.tEXt, [0x54, 0x69, 0x74, 0x6C, 0x65, 0, 0x63, 0x61, 0x66, 0xE9, 0x0A], reads: \.texts, as: [text])
            Tests.refuses(.tEXt, [[], [0, 0x61], [0x61], [0x61, 0, 0x62, 0, 0x63]])
        }

        @Test
        func `Each Latin-1 character is one byte of a tEXt chunk`() throws {
            let characters = Array(UInt8(1)...255)
            let string = String(String.UnicodeScalarView(characters.map { Unicode.Scalar($0) }))
            let text = try #require(W3C.PNG.Text(keyword: Tests.keyword("a"), string: string, form: .latin))
            try Tests.expect(.tEXt, [0x61, 0] + characters, reads: \.texts, as: [text])
        }

        @Test
        func `zTXt holds compressed Latin-1 text`() throws {
            let text = try #require(W3C.PNG.Text(keyword: Tests.keyword("a"), string: "\u{ff}b", form: .latin, compression: .zlib))
            try Tests.expect(.zTXt, [0x61, 0, 0] + Tests.stored([0xFF, 0x62]), reads: \.texts, as: [text])
            Tests.refuses(
                .zTXt,
                [[], [0x61], [0x61, 0], [0x61, 0, 1] + Tests.stored([0x62]), [0x61, 0, 0, 1, 2, 3], [0x61, 0, 0] + Tests.stored([0]), [0x61, 0, 0] + Tests.stored([0x62]) + [0]]
            )
        }

        @Test
        func `iTXt holds UTF-8 text with its language, compressed or not`() throws {
            let form = W3C.PNG.Text.Form.international(language: W3C.PNG.Text.Language("nl-NL"), keyword: "\u{e9}")
            let plain = try #require(W3C.PNG.Text(keyword: Tests.keyword("a"), string: "\u{20ac}", form: form))
            let head: [UInt8] = [0x6E, 0x6C, 0x2D, 0x4E, 0x4C, 0, 0xC3, 0xA9, 0]
            try Tests.expect(.iTXt, [0x61, 0, 0, 0] + head + [0xE2, 0x82, 0xAC], reads: \.texts, as: [plain])
            let packed = try #require(W3C.PNG.Text(keyword: Tests.keyword("a"), string: "\u{20ac}", form: form, compression: .zlib))
            try Tests.expect(.iTXt, [0x61, 0, 1, 0] + head + Tests.stored([0xE2, 0x82, 0xAC]), reads: \.texts, as: [packed])
            Tests.refuses(
                .iTXt,
                [
                    [], [0x61], [0x61, 0], [0x61, 0, 0], [0x61, 0, 0, 0], [0x61, 0, 0, 0, 0], [0x61, 0, 2, 0, 0, 0], [0x61, 0, 1, 1, 0, 0] + Tests.stored([]),
                    [0x61, 0, 1, 0, 0, 0, 9], [0x61, 0, 0, 0, 0x2D, 0, 0], [0x61, 0, 0, 0, 0, 0xFF, 0], [0x61, 0, 0, 0, 0, 0, 0xFF],
                    [0x61, 0, 0, 0, 0, 0, 0x62, 0],
                ]
            )
        }

        @Test(arguments: ["", "en", "en-GB", "es-419", "zh-Hans", "zh-Hans-CN", "tlh-Cyrl-AQ", "ar-AE-u-nu-latn", "x-private", "x-abcdefgh"])
        func `The language tags the standard names are read and written`(tag: String) throws {
            let data = [0x61, 0, 0, 0] + Array(tag.utf8) + [0, 0, 0x62]
            let image = try W3C.PNG.parse(Tests.file(.iTXt, data, colorType: .grayscale))
            let text = try #require(W3C.PNG.chunks(W3C.PNG.serialize(image)).first { $0.kind == .iTXt })
            #expect(text.data.map(\.underlying) == data)
        }

        @Test(arguments: ["", "-", "en-", "-en", "en--GB", "en GB", "e\u{e9}", "1a", "abcdefghi", "en-abcdefghi"])
        func `A string that is no well-formed language tag is refused`(string: String) {
            #expect(W3C.PNG.Text.Language(string) == nil)
        }

        @Test
        func `The compression method of uncompressed text is ignored`() throws {
            let image = try W3C.PNG.parse(Tests.file(.iTXt, [0x61, 0, 0, 9, 0, 0, 0x62], colorType: .grayscale))
            #expect(image.metadata.texts.first?.string == "b")
        }

        @Test(arguments: ["", " a", "a ", "a  b", "a\u{a0}b", "a\nb", "a\u{7f}", "\u{20ac}", String(repeating: "a", count: 80)])
        func `A string that is no keyword is refused`(string: String) {
            #expect(W3C.PNG.Keyword(string) == nil)
        }

        @Test
        func `A keyword has one to seventy-nine printable Latin-1 characters`() {
            for string in ["a", "a b", "\u{a1}\u{ff}", String(repeating: "\u{e9}", count: 79)] {
                #expect(W3C.PNG.Keyword(string)?.string == string)
            }
        }

        @Test
        func `Text that its form cannot hold does not exist`() throws {
            let keyword = try Tests.keyword("a")
            #expect(W3C.PNG.Text(keyword: keyword, string: "\u{20ac}", form: .latin) == nil)
            #expect(W3C.PNG.Text(keyword: keyword, string: "\0", form: .latin) == nil)
            #expect(W3C.PNG.Text(keyword: keyword, string: "", form: .international(language: nil, keyword: "\0")) == nil)
        }
    }
}

extension `W3C.PNG.Metadata Tests` {
    @Suite
    struct Unrecognized {
        typealias Tests = `W3C.PNG.Metadata Tests`

        private static func image(
            _ metadata: W3C.PNG.Metadata,
            colorType: W3C.PNG.ColorType = .grayscale,
            palette: [W3C.PNG.PaletteEntry]? = nil
        ) throws(W3C.PNG.Image.Error) -> W3C.PNG.Image {
            let pixels = [Byte](repeating: Byte(0), count: colorType.channels)
            return try W3C.PNG.Image(width: 1, height: 1, colorType: colorType, bitDepth: 8, rawPixels: pixels, palette: palette, metadata: metadata)
        }

        @Test
        func `Unknown ancillary chunks keep their names, their order and their place`() throws {
            let first = Chunks.chunk(try #require(Kind("acTL")), [1])
            let second = Chunks.chunk(try #require(Kind("prVt")), [2])
            let reserved = Chunks.chunk(try #require(Kind("abcd")), [3])
            let chunks = [
                Chunks.header(colorType: .rgb), first, second, Chunks.chunk(.plte, [1, 2, 3]), second, Chunks.data(colorType: .rgb), reserved, first,
                Chunks.chunk(.iend),
            ]
            let image = try W3C.PNG.parse(Chunks.file(chunks))
            #expect(
                image.metadata.unrecognized == [
                    .init(chunk: first, position: .beforePalette), .init(chunk: second, position: .beforePalette),
                    .init(chunk: second, position: .beforeData), .init(chunk: reserved, position: .afterData),
                    .init(chunk: first, position: .afterData),
                ]
            )
            #expect(try W3C.PNG.chunks(W3C.PNG.serialize(image)).map(\.kind) == chunks.map(\.kind))
            #expect(try W3C.PNG.parse(W3C.PNG.serialize(image)) == image)
        }

        @Test
        func `A chunk that is critical or known is not an unrecognized one`() throws {
            for kind in [Kind.idat, .tEXt, .gAMA, try #require(Kind("NEWx"))] {
                var metadata = W3C.PNG.Metadata()
                metadata.unrecognized = [.init(chunk: Chunks.chunk(kind), position: .beforeData)]
                #expect(throws: W3C.PNG.Image.Error.metadata(kind)) { try Self.image(metadata) }
            }
        }

        @Test
        func `A place before the palette needs a palette`() throws {
            let kind = try #require(Kind("prVt"))
            var metadata = W3C.PNG.Metadata()
            metadata.unrecognized = [.init(chunk: Chunks.chunk(kind), position: .beforePalette)]
            #expect(throws: W3C.PNG.Image.Error.metadata(kind)) { try Self.image(metadata) }
        }

        @Test
        func `Metadata that does not fit the image is refused`() throws {
            var metadata = W3C.PNG.Metadata()
            metadata.transparency = .gray(256)
            #expect(throws: W3C.PNG.Image.Error.metadata(.tRNS)) { try Self.image(metadata) }
            metadata.transparency = .rgb(red: 0, green: 0, blue: 0)
            #expect(throws: W3C.PNG.Image.Error.metadata(.tRNS)) { try Self.image(metadata) }
            metadata = .init()
            metadata.background = .index(0)
            #expect(throws: W3C.PNG.Image.Error.metadata(.bKGD)) { try Self.image(metadata) }
            metadata = .init()
            metadata.significantBits = .gray(9)
            #expect(throws: W3C.PNG.Image.Error.metadata(.sBIT)) { try Self.image(metadata) }
            metadata = .init()
            metadata.histogram = .init(frequencies: [1])
            #expect(throws: W3C.PNG.Image.Error.metadata(.hIST)) { try Self.image(metadata) }
            metadata = .init()
            let palette = try #require(W3C.PNG.SuggestedPalette(name: Tests.keyword("a"), depth: .eight, entries: []))
            metadata.suggestedPalettes = [palette, palette]
            #expect(throws: W3C.PNG.Image.Error.metadata(.sPLT)) { try Self.image(metadata) }
        }
    }
}
