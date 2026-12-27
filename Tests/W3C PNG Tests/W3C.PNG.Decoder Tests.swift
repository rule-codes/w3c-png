import Byte
import CRC
import Cardinal
import Testing

import W3C_PNG

@Suite
struct `W3C.PNG.Decoder Tests` {

    struct Collected: Equatable {
        var header: W3C.PNG.Header?
        var rows: [W3C.PNG.Row] = []
        var passes: [W3C.PNG.Pass] = []
        var ended = false

        var pixels: [Byte] {
            header?.interlacing == .adam7 ? passes.last?.pixels ?? [] : rows.flatMap(\.bytes)
        }

        mutating func take(_ event: W3C.PNG.Decoder.Event) {
            switch event {
            case .header(let header): self.header = header
            case .row(let row): rows.append(row)
            case .pass(let pass): passes.append(pass)
            case .end: ended = true
            case .chunk, .data: break
            }
        }
    }

    static func decode(_ pieces: [ArraySlice<Byte>]) throws(W3C.PNG.ParseError) -> Collected {
        var decoder = W3C.PNG.Decoder()
        var collected = Collected()
        for piece in pieces {
            try decoder.update(piece) { collected.take($0) }
        }
        try decoder.finish()
        return collected
    }

    static func image(
        _ colorType: W3C.PNG.ColorType,
        bitDepth: Int,
        interlacing: W3C.PNG.Interlacing,
        width: Int = 9,
        height: Int = 10
    ) throws -> (image: W3C.PNG.Image, file: [Byte]) {
        let scanline = (width * colorType.channels * bitDepth + 7) / 8
        var pixels = (0..<(scanline * height)).map { Byte(bitPattern: UInt8(truncatingIfNeeded: $0 &* 37 &+ 11)) }
        let padding = scanline * 8 - width * colorType.channels * bitDepth
        for row in 0..<height {
            let last = (row + 1) * scanline - 1
            pixels[last] = Byte(bitPattern: pixels[last].underlying & (0xFF &<< UInt8(padding)))
        }
        let palette: [W3C.PNG.PaletteEntry]? =
            colorType == .indexed
            ? (0..<(1 << bitDepth)).map {
                W3C.PNG.PaletteEntry(r: Byte(bitPattern: UInt8($0)), g: Byte(bitPattern: 0), b: Byte(bitPattern: 0))
            } : nil
        let image = try W3C.PNG.Image(
            width: Cardinal(UInt(width)),
            height: Cardinal(UInt(height)),
            colorType: colorType,
            bitDepth: Cardinal(UInt(bitDepth)),
            rawPixels: pixels,
            palette: palette
        )
        return (image, W3C.PNG.serialize(image, interlacing: interlacing))
    }

    static let formats: [(W3C.PNG.ColorType, Int)] = [
        (.grayscale, 1), (.grayscale, 16), (.rgb, 8), (.rgb, 16), (.indexed, 2), (.indexed, 8), (.grayscaleAlpha, 8),
        (.grayscaleAlpha, 16), (.rgba, 8), (.rgba, 16),
    ]

    @Test(arguments: W3C.PNG.Interlacing.allCases)
    func `Every split into two pieces and pieces of one byte give the picture of the whole`(
        interlacing: W3C.PNG.Interlacing
    ) throws {
        for (colorType, bitDepth) in Self.formats {
            let (image, file) = try Self.image(colorType, bitDepth: bitDepth, interlacing: interlacing)
            let whole = try Self.decode([file[...]])
            #expect(whole.pixels == image.rawPixels, "\(colorType) \(bitDepth)")
            #expect(whole.ended)
            #expect(try Self.decode(file.indices.map { file[$0...$0] }) == whole, "\(colorType) \(bitDepth)")
            for split in 0...file.count {
                #expect(try Self.decode([file[..<split], file[split...]]) == whole, "\(colorType) \(bitDepth) \(split)")
            }
        }
    }

    @Test
    func `The header and each chunk before the picture data come before the data`() throws {
        var metadata = W3C.PNG.Metadata()
        metadata.density = .init(x: 1, y: 2, unit: .metre)
        let image = try W3C.PNG.Image(width: 1, height: 1, colorType: .grayscale, bitDepth: 8, rawPixels: [Byte(0)], metadata: metadata)
        let file = W3C.PNG.serialize(image)
        var decoder = W3C.PNG.Decoder()
        var events: [W3C.PNG.Decoder.Event] = []
        try decoder.update(file.prefix(33)) { events.append($0) }
        #expect(events == [.header(try W3C.PNG.Header(parsing: file))])
        #expect(decoder.header?.width == 1)
        let physical = 33 + 12 + 9
        try decoder.update(file[33..<physical]) { events.append($0) }
        #expect(events.count == 2)
        #expect(decoder.metadata.density == metadata.density)
        try decoder.update(file[physical..<(physical + 8)]) { events.append($0) }
        #expect(events.last == .data)
    }

    @Test
    func `Rows come as they are complete, before the file ends`() throws {
        var seed: UInt32 = 1
        let pixels: [Byte] = (0..<(64 * 4096)).map { _ in
            seed = seed &* 1_103_515_245 &+ 12345
            return Byte(bitPattern: UInt8(truncatingIfNeeded: seed >> 24))
        }
        let image = try W3C.PNG.Image(width: 64, height: 4096, colorType: .grayscale, bitDepth: 8, rawPixels: pixels)
        let file = W3C.PNG.serialize(image)
        var decoder = W3C.PNG.Decoder()
        var rows: [W3C.PNG.Row] = []
        try decoder.update(file.prefix(file.count / 2)) { event in
            if case .row(let row) = event { rows.append(row) }
        }
        #expect(rows.count > 1000 && rows.count < 4096)
        #expect(rows.map(\.y) == Array(0..<rows.count))
        #expect(rows.flatMap(\.bytes) == Array(pixels.prefix(rows.count * 64)))
    }

    @Test
    func `Each pass of an interlaced picture gives its rows and what is known of the whole picture`() throws {
        let (image, file) = try Self.image(.rgb, bitDepth: 8, interlacing: .adam7)
        let collected = try Self.decode([file[...]])
        #expect(collected.passes.map(\.number) == [1, 2, 3, 4, 5, 6, 7])
        #expect(collected.passes.map(\.columnStride) == [8, 4, 4, 2, 2, 1, 1])
        #expect(collected.passes.map(\.rowStride) == [8, 8, 4, 4, 2, 2, 1])
        for pass in collected.passes {
            #expect(pass.pixels.count == image.rawPixels.count)
            for y in stride(from: 0, to: image.height, by: pass.rowStride) {
                for x in stride(from: 0, to: image.width, by: pass.columnStride) {
                    let start = (y * image.width + x) * 3
                    #expect(pass.pixels[start..<(start + 3)] == image.rawPixels[start..<(start + 3)])
                }
            }
        }
        for row in collected.rows {
            let bytes = (0..<row.width).flatMap { column in
                let start = (row.y * image.width + row.x + column * row.step) * 3
                return image.rawPixels[start..<(start + 3)]
            }
            #expect(row.bytes == bytes)
            #expect(row.pass != nil)
        }
    }

    @Test(arguments: W3C.PNG.Interlacing.allCases)
    func `A file cut short gives the rows it holds and then the error`(interlacing: W3C.PNG.Interlacing) throws {
        let (_, file) = try Self.image(.rgba, bitDepth: 8, interlacing: interlacing, width: 32, height: 32)
        let whole = try Self.decode([file[...]])
        var most = 0
        for length in 0..<file.count {
            var decoder = W3C.PNG.Decoder()
            var collected = Self.Collected()
            try decoder.update(file.prefix(length)) { collected.take($0) }
            #expect(throws: W3C.PNG.ParseError.self) { try decoder.finish() }
            #expect(collected.rows == Array(whole.rows.prefix(collected.rows.count)))
            #expect(!collected.ended)
            most = max(most, collected.rows.count)
        }
        #expect(most == whole.rows.count)
    }

    @Test(arguments: [(0, W3C.PNG.ParseError.invalidSignature), (8, .missingIHDR), (20, .truncatedChunk), (33, .missingIEND)])
    func `The error says where the file was cut`(length: Int, error: W3C.PNG.ParseError) throws {
        let (_, file) = try Self.image(.rgb, bitDepth: 8, interlacing: .none)
        #expect(throws: error) { try Self.decode([file.prefix(length)]) }
    }

    @Test
    func `A wrong checksum of the picture data is refused after pieces too`() throws {
        var (_, file) = try Self.image(.rgb, bitDepth: 8, interlacing: .none)
        let checksum = file.count - 13
        file[checksum] = Byte(bitPattern: file[checksum].underlying ^ 1)
        #expect(throws: W3C.PNG.ParseError.crcMismatch) { try Self.decode(file.indices.map { file[$0...$0] }) }
        #expect(throws: W3C.PNG.ParseError.crcMismatch) { try W3C.PNG.parse(file) }
    }

    @Test
    func `Bytes after the end in a later piece are refused, and the decoder stays refused`() throws {
        let (_, file) = try Self.image(.rgb, bitDepth: 8, interlacing: .none)
        var decoder = W3C.PNG.Decoder()
        try decoder.update(file) { _ in }
        #expect(throws: W3C.PNG.ParseError.dataAfterIEND) { try decoder.update([Byte(0)]) { _ in } }
        #expect(throws: W3C.PNG.ParseError.dataAfterIEND) { try decoder.finish() }
    }

    private static func claiming(width: UInt32, height: UInt32, interlace: UInt8 = 0) -> [Byte] {
        let be32 = { (value: UInt32) in [24, 16, 8, 0].map { Byte(bitPattern: UInt8(truncatingIfNeeded: value >> $0)) } }
        var header = be32(width) + be32(height)
        header += [8, 6, 0, 0, interlace].map { Byte($0) }
        let chunks = [
            W3C.PNG.Chunk(kind: .ihdr, data: header),
            W3C.PNG.Chunk(kind: .idat, data: IETF.RFC.`1950`.compress([0, 1, 2, 3, 4].map { Byte(UInt8($0)) })),
            W3C.PNG.Chunk(kind: .iend, data: []),
        ].compactMap(\.self)
        var file: [Byte] = []
        W3C.PNG.serialize(chunks: chunks, into: &file)
        return file
    }

    @Test(arguments: [
        W3C.PNG.Limit(width: 100), W3C.PNG.Limit(height: 100), W3C.PNG.Limit(size: 1_048_576),
    ])
    func `A header that claims a huge picture is refused at the header`(limit: W3C.PNG.Limit) {
        let file = Self.claiming(width: 0x7FFF_FFFF, height: 0x7FFF_FFFF)
        var decoder = W3C.PNG.Decoder(limit: limit)
        var events = 0
        #expect(throws: W3C.PNG.ParseError.exceedsLimit) { try decoder.update(file) { _ in events += 1 } }
        #expect(events == 0)
        #expect(decoder.header == nil)
        #expect(throws: W3C.PNG.ParseError.exceedsLimit) { try W3C.PNG.parse(file, limit: limit) }
    }

    @Test(arguments: [UInt8(0), 1])
    func `Without a limit a huge claim with little data costs only the data`(interlace: UInt8) {
        let file = Self.claiming(width: 0x00FF_FFFF, height: 0x00FF_FFFF, interlace: interlace)
        #expect(throws: W3C.PNG.ParseError.invalidDataSize) { try W3C.PNG.parse(file) }
    }

    @Test
    func `A picture and a chunk of exactly the limit are read, and one byte less is refused`() throws {
        var metadata = W3C.PNG.Metadata()
        metadata.exif = W3C.PNG.Exif(bytes: [0x4D, 0x4D, 0, 0x2A, 0, 0, 0, 0].map { Byte(UInt8($0)) })
        let image = try W3C.PNG.Image(
            width: 2,
            height: 4,
            colorType: .grayscale,
            bitDepth: 8,
            rawPixels: [Byte](repeating: Byte(7), count: 8),
            metadata: metadata
        )
        let file = W3C.PNG.serialize(image)
        #expect(try W3C.PNG.parse(file, limit: .init(width: 2, height: 4, size: 8)) == image)
        #expect(throws: W3C.PNG.ParseError.exceedsLimit) { try W3C.PNG.parse(file, limit: .init(size: 7)) }
        #expect(throws: W3C.PNG.ParseError.exceedsLimit) { try W3C.PNG.parse(file, limit: .init(width: 1)) }
        #expect(throws: W3C.PNG.ParseError.exceedsLimit) { try W3C.PNG.parse(file, limit: .init(height: 3)) }
        let wide = try W3C.PNG.Image(width: 1, height: 1, colorType: .grayscale, bitDepth: 8, rawPixels: [Byte(7)], metadata: metadata)
        #expect(throws: W3C.PNG.ParseError.exceedsLimit) { try W3C.PNG.parse(W3C.PNG.serialize(wide), limit: .init(size: 7)) }
    }

    @Test
    func `A decoder states the palette and the color information it has read`() throws {
        let palette = [W3C.PNG.PaletteEntry(r: Byte(1), g: Byte(2), b: Byte(3))]
        let image = try W3C.PNG.Image(
            width: 1,
            height: 1,
            colorType: .indexed,
            bitDepth: 8,
            rawPixels: [Byte(0)],
            palette: palette,
            cicp: .displayP3,
            sRGB: .saturation,
            gamma: .linear
        )
        var decoder = W3C.PNG.Decoder()
        try decoder.update(W3C.PNG.serialize(image)) { _ in }
        #expect(decoder.palette == palette)
        #expect(decoder.cicp == .displayP3)
        #expect(decoder.sRGB == .saturation)
        #expect(decoder.gamma == .linear)
    }

    @Test
    func `A header does not count against the limit of the picture`() throws {
        let image = try W3C.PNG.Image(width: 1, height: 1, colorType: .grayscale, bitDepth: 8, rawPixels: [Byte(7)])
        #expect(try W3C.PNG.parse(W3C.PNG.serialize(image), limit: .init(size: 1)) == image)
    }

    @Test
    func `A decoder knows nothing before the header, and gives its error again after a failure`() {
        var decoder = W3C.PNG.Decoder()
        #expect(decoder.header == nil)
        #expect(decoder.palette == nil && decoder.cicp == nil && decoder.sRGB == nil && decoder.gamma == nil)
        #expect(decoder.metadata == W3C.PNG.Metadata())
        #expect(throws: W3C.PNG.ParseError.invalidSignature) { try decoder.update([Byte(0)]) { _ in } }
        #expect(throws: W3C.PNG.ParseError.invalidSignature) { try decoder.update([Byte(0x89)]) { _ in } }
    }

    @Test
    func `The limit holds for the other chunks and for what they inflate to`() throws {
        let keyword = try #require(W3C.PNG.Keyword("Comment"))
        var metadata = W3C.PNG.Metadata()
        let long = String(repeating: "a", count: 100_000)
        metadata.texts = [try #require(W3C.PNG.Text(keyword: keyword, string: long, form: .latin, compression: .zlib))]
        let image = try W3C.PNG.Image(width: 1, height: 1, colorType: .grayscale, bitDepth: 8, rawPixels: [Byte(0)], metadata: metadata)
        let file = W3C.PNG.serialize(image)
        #expect(try W3C.PNG.parse(file, limit: .init(size: 200_000)) == image)
        #expect(throws: W3C.PNG.ParseError.exceedsLimit) { try W3C.PNG.parse(file, limit: .init(size: 50_000)) }
        #expect(throws: W3C.PNG.ParseError.exceedsLimit) { try W3C.PNG.parse(file, limit: .init(size: 100)) }
    }
}
