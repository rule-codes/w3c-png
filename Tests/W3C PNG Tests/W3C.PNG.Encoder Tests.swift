import Byte
import Testing

import W3C_PNG

@Suite
struct `W3C.PNG.Encoder Tests` {

    @Test(arguments: W3C.PNG.Interlacing.allCases)
    func `The rows a decoder gives write a file of the same picture`(interlacing: W3C.PNG.Interlacing) throws {
        for (colorType, bitDepth) in `W3C.PNG.Decoder Tests`.formats {
            let (image, file) = try `W3C.PNG.Decoder Tests`.image(colorType, bitDepth: bitDepth, interlacing: interlacing)
            var encoder = try W3C.PNG.Encoder(
                width: 9,
                height: 10,
                colorType: colorType,
                bitDepth: .init(UInt(bitDepth)),
                palette: image.palette,
                interlacing: interlacing
            )
            #expect(encoder.width == 9 && encoder.height == 10)
            #expect(encoder.colorType == colorType && encoder.bitDepth == bitDepth)
            var output: [Byte] = []
            for row in try `W3C.PNG.Decoder Tests`.decode([file[...]]).rows {
                #expect(encoder.rowByteCount == row.bytes.count)
                try encoder.update(row.bytes, into: &output)
            }
            #expect(encoder.rowByteCount == nil)
            try encoder.finish(into: &output)
            #expect(output == file, "\(colorType) \(bitDepth)")
        }
    }

    @Test
    func `Bytes come as the rows go in`() throws {
        var encoder = try W3C.PNG.Encoder(width: 1024, height: 1024, colorType: .grayscale, bitDepth: 8)
        var seed: UInt32 = 1
        var pixels: [Byte] = []
        var output: [Byte] = []
        var halfway = 0
        for y in 0..<1024 {
            let row: [Byte] = (0..<1024).map { _ in
                seed = seed &* 1_103_515_245 &+ 12345
                return Byte(bitPattern: UInt8(truncatingIfNeeded: seed >> 24))
            }
            pixels += row
            try encoder.update(row, into: &output)
            if y == 511 { halfway = output.count }
        }
        try encoder.finish(into: &output)
        #expect(halfway > 300_000)
        #expect(try W3C.PNG.chunks(output).filter { $0.kind == .idat }.count > 16)
        #expect(try W3C.PNG.parse(output).rawPixels == pixels)
    }

    @Test
    func `Bytes of a row longer than a batch come before the last row`() throws {
        var encoder = try W3C.PNG.Encoder(width: 100_000, height: 5, colorType: .grayscale, bitDepth: 8)
        var seed: UInt32 = 1
        var output: [Byte] = []
        for _ in 0..<4 {
            let row: [Byte] = (0..<100_000).map { _ in
                seed = seed &* 1_103_515_245 &+ 12345
                return Byte(bitPattern: UInt8(truncatingIfNeeded: seed >> 24))
            }
            try encoder.update(row, into: &output)
        }
        #expect(output.count > 250_000)
    }

    @Test
    func `A row of another length, a row too many and a missing row are refused`() throws {
        var encoder = try W3C.PNG.Encoder(width: 2, height: 1, colorType: .grayscale, bitDepth: 8)
        var output: [Byte] = []
        #expect(throws: W3C.PNG.Image.Error.pixels) { try encoder.update([Byte(0)], into: &output) }
        #expect(output.isEmpty)
        let unfinished = encoder
        #expect(throws: W3C.PNG.Image.Error.pixels) {
            var copy = [Byte]()
            try unfinished.finish(into: &copy)
        }
        try encoder.update([Byte(0), Byte(1)], into: &output)
        #expect(throws: W3C.PNG.Image.Error.pixels) { try encoder.update([Byte(0), Byte(1)], into: &output) }
    }

    @Test
    func `A header that no picture can have is refused`() {
        #expect(throws: W3C.PNG.Image.Error.dimensions) {
            try W3C.PNG.Encoder(width: 0, height: 1, colorType: .grayscale, bitDepth: 8)
        }
        #expect(throws: W3C.PNG.Image.Error.bitDepth) {
            try W3C.PNG.Encoder(width: 1, height: 1, colorType: .rgb, bitDepth: 4)
        }
        #expect(throws: W3C.PNG.Image.Error.metadata(.tRNS)) {
            var metadata = W3C.PNG.Metadata()
            metadata.transparency = .gray(2)
            return try W3C.PNG.Encoder(width: 1, height: 1, colorType: .grayscale, bitDepth: 1, metadata: metadata)
        }
        #expect(throws: W3C.PNG.Image.Error.palette) {
            try W3C.PNG.Encoder(width: 1, height: 1, colorType: .indexed, bitDepth: 8)
        }
    }
}
