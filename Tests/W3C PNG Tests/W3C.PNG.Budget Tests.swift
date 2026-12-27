import Byte
import Testing

@testable import W3C_PNG

@Suite
struct `W3C.PNG.Budget Tests` {

    private static func bytes(_ count: Int, start: [UInt8] = []) -> [Byte] {
        unsafe [Byte](unsafeUninitializedCapacity: count) { buffer, initialized in
            for (index, byte) in start.enumerated() { unsafe buffer[index] = Byte(byte) }
            initialized = count
        }
    }

    @Test
    func `A budget is spent to its last byte and not past it`() {
        var budget = W3C.PNG.Budget(5)
        let first = budget.spend(3)
        let second = budget.spend(2)
        #expect(first && second && budget.remaining == 0 && !budget.isExceeded)
        let third = budget.spend(1)
        #expect(!third && budget.isExceeded)
    }

    @Test
    func `Compressed data also spend what a block that does not shrink costs`() {
        var exact = W3C.PNG.Budget(512 + 1 + 1024)
        let fits = exact.spend(compressing: 512)
        #expect(fits && exact.remaining == 0)
        var short = W3C.PNG.Budget(512 + 1024)
        let isShort = short.spend(compressing: 512)
        #expect(!isShort)
    }

    @Test
    func `A chunk holds at most two to the thirty-first minus one bytes`() {
        let limit = Int(Int32.max)
        #expect(W3C.PNG.Chunk(kind: .tEXt, data: Self.bytes(limit))?.data.count == limit)
        #expect(W3C.PNG.Chunk(kind: .tEXt, data: Self.bytes(limit + 1)) == nil)
    }

    @Test
    func `A text takes the room of the longest keyword, its names and its characters`() throws {
        let language = try #require(W3C.PNG.Text.Language("nl-NL"))
        let keyword = try #require(W3C.PNG.Keyword(String(repeating: "k", count: 79)))
        let texts: [(W3C.PNG.Text.Form, W3C.PNG.Text.Compression, UInt)] = [
            (.latin, .none, 84 + 2), (.latin, .zlib, 84 + 2 + 1024),
            (.international(language: language, keyword: "naam"), .none, 84 + 9 + 3),
            (.international(language: nil, keyword: "naam"), .zlib, 84 + 4 + 3 + 1024),
        ]
        for (form, compression, room) in texts {
            #expect(W3C.PNG.Text.fits("\u{e9}a", form: form, compression: compression, in: .init(room)))
            #expect(!W3C.PNG.Text.fits("\u{e9}a", form: form, compression: compression, in: .init(room - 1)))
            let text = try #require(W3C.PNG.Text(keyword: keyword, string: "\u{e9}a", form: form, compression: compression))
            #expect(text.data(level: .none).count <= Int(room))
        }
    }

    @Test
    func `A profile, a palette or a text that no chunk can hold is refused`() throws {
        let long = Int(Int32.max) + 1
        let tiff: [UInt8] = [0x4D, 0x4D, 0, 0x2A]
        #expect(W3C.PNG.Exif(bytes: Self.bytes(long - 1, start: tiff)) != nil)
        #expect(W3C.PNG.Exif(bytes: Self.bytes(long, start: tiff)) == nil)
        var metadata = W3C.PNG.Metadata()
        metadata.profile = W3C.PNG.ICCProfile(name: try #require(W3C.PNG.Keyword("a")), bytes: Self.bytes(long - 1))
        #expect(throws: W3C.PNG.Image.Error.metadata(.iCCP)) {
            try W3C.PNG.Image(width: 1, height: 1, colorType: .grayscale, bitDepth: 8, rawPixels: [Byte(0)], metadata: metadata)
        }
    }
}
