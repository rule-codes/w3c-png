import Byte
import Cardinal
import Ordinal
import Raster
import Testing
import W3C_Compositing

@testable import W3C_PNG

@Suite
struct `W3C.PNG.Image+pixels Tests` {
    private static let kinds: [(W3C.PNG.ColorType, Int)] = [
        (.grayscale, 1), (.grayscale, 2), (.grayscale, 4), (.grayscale, 8), (.grayscale, 16),
        (.rgb, 8), (.rgb, 16), (.indexed, 1), (.indexed, 2), (.indexed, 4), (.indexed, 8),
        (.grayscaleAlpha, 8), (.grayscaleAlpha, 16), (.rgba, 8), (.rgba, 16),
    ]

    private static func palette(_ count: Int) -> [W3C.PNG.PaletteEntry] {
        (0..<count).map { .init(r: Byte(UInt8($0)), g: Byte(UInt8(255 - $0)), b: Byte(UInt8($0 / 2))) }
    }

    private static func packed(_ rows: [[UInt16]], bitDepth: Int) -> [Byte] {
        rows.flatMap { row -> [Byte] in
            var bits: [UInt8] = []
            for sample in row {
                for shift in stride(from: bitDepth - 1, through: 0, by: -1) {
                    bits.append(UInt8((sample >> shift) & 1))
                }
            }
            while !bits.count.isMultiple(of: 8) { bits.append(0) }
            return stride(from: 0, to: bits.count, by: 8).map { start in
                Byte(bits[start..<(start + 8)].reduce(0) { $0 << 1 | $1 })
            }
        }
    }

    private static func image(
        _ colorType: W3C.PNG.ColorType,
        _ bitDepth: Int,
        _ rows: [[UInt16]],
        palette: [W3C.PNG.PaletteEntry]? = nil,
        transparency: W3C.PNG.Transparency? = nil
    ) throws -> W3C.PNG.Image {
        var metadata = W3C.PNG.Metadata()
        metadata.transparency = transparency
        return try W3C.PNG.Image(
            width: Cardinal(UInt(rows[0].count / colorType.channels)),
            height: Cardinal(UInt(rows.count)),
            colorType: colorType,
            bitDepth: Cardinal(UInt(bitDepth)),
            rawPixels: packed(rows, bitDepth: bitDepth),
            palette: palette,
            metadata: metadata
        )
    }

    @Test
    func `The samples of every color type and depth are whole numbers without the unused bits`() throws {
        for (colorType, bitDepth) in Self.kinds {
            for width in [1, 3, 5, 9] {
                let highest = UInt16.max >> (16 - bitDepth)
                let rows = (0..<2).map { row in
                    (0..<(width * colorType.channels)).map { index in
                        index == 0 ? highest : UInt16(truncatingIfNeeded: (row + index) * 4681) & highest
                    }
                }
                let palette = colorType == .indexed ? Self.palette(1 << bitDepth) : nil
                let image = try Self.image(colorType, bitDepth, rows, palette: palette)
                #expect(image.samples == rows.flatMap { $0 }, "\(colorType) \(bitDepth) \(width)")
            }
        }
    }

    @Test
    func `Sample depth rescaling rounds the linear value as section 13_12 says`() {
        #expect(W3C.PNG.rescale(27, from: 31, to: 255) == 222)
        #expect(W3C.PNG.rescale(0, from: 31, to: 255) == 0)
        #expect(W3C.PNG.rescale(31, from: 31, to: 255) == 255)
        #expect(W3C.PNG.rescale(128, from: 255, to: 65535) == 32896)
        #expect(W3C.PNG.rescale(32896, from: 65535, to: 255) == 128)
        #expect(W3C.PNG.rescale(128, from: 65535, to: 255) == 0)
        #expect(W3C.PNG.rescale(129, from: 65535, to: 255) == 1)
        #expect(W3C.PNG.rescale(65535, from: 65535, to: 255) == 255)
    }

    @Test
    func `Grey is read as grey with alpha and as color in 8 and 16 bits`() throws {
        let image = try Self.image(.grayscale, 2, [[0, 1, 3]])
        let narrow = try image.grayscaleAlpha(of: UInt8.self)
        #expect(narrow.pixels == [.init(gray: 0), .init(gray: 85), .init(gray: 255)])
        let wide = try image.grayscaleAlpha(of: UInt16.self)
        #expect(wide.pixels == [.init(gray: 0), .init(gray: 21845), .init(gray: 65535)])
        let color: Raster<W3C.PNG.RGBA<UInt8>> = try image.rgba()
        #expect(color.pixels[1] == .init(red: 85, green: 85, blue: 85))
    }

    @Test
    func `Sixteen bit samples are rounded down to 8 bits`() throws {
        let image = try Self.image(.rgba, 16, [[0, 128, 129, 65535]])
        #expect(try image.rgba(of: UInt8.self).pixels == [.init(red: 0, green: 0, blue: 1, alpha: 255)])
        #expect(throws: W3C.PNG.Conversion.Error.color(x: 0, y: 0)) {
            try image.grayscaleAlpha(of: UInt8.self)
        }
    }

    @Test
    func `The palette is looked up and an index outside it is refused with its place`() throws {
        let palette = Self.palette(2)
        let image = try Self.image(.indexed, 2, [[0, 1, 0], [1, 0, 3]], palette: [palette[0], palette[1]])
        #expect(throws: W3C.PNG.Conversion.Error.index(3, x: 2, y: 1)) {
            try image.rgba(of: UInt8.self)
        }
        let next = try Self.image(.indexed, 2, [[2]], palette: palette)
        #expect(throws: W3C.PNG.Conversion.Error.index(2, x: 0, y: 0)) { try next.rgba(of: UInt8.self) }
        let inside = try Self.image(.indexed, 2, [[1, 0, 1]], palette: palette)
        #expect(try inside.rgba(of: UInt8.self).pixels[0] == .init(red: 1, green: 254, blue: 0))
        #expect(try inside.rgba(of: UInt16.self).pixels[0] == .init(red: 257, green: 65278, blue: 0))
    }

    @Test
    func `The transparency of a palette is applied and entries past it are opaque`() throws {
        let image = try Self.image(
            .indexed,
            4,
            [[0, 1, 2]],
            palette: Self.palette(3),
            transparency: .palette([Byte(0), Byte(128)])
        )
        #expect(try image.rgba(of: UInt8.self).pixels.map(\.alpha) == [0, 128, 255])
    }

    @Test
    func `One transparent color is matched at the depth of the picture`() throws {
        let gray = try Self.image(.grayscale, 4, [[5, 6]], transparency: .gray(5))
        #expect(try gray.rgba(of: UInt8.self).pixels.map(\.alpha) == [0, 255])
        #expect(try gray.grayscaleAlpha(of: UInt16.self).pixels.map(\.alpha) == [0, 65535])
        let color = try Self.image(.rgb, 16, [[1, 2, 3, 1, 2, 4]], transparency: .rgb(red: 1, green: 2, blue: 3))
        #expect(try color.rgba(of: UInt8.self).pixels.map(\.alpha) == [0, 255])
    }

    @Test
    func `Every color type and depth goes to pixels and back, with unused bits at the end of a row`() throws {
        for (colorType, bitDepth) in Self.kinds {
            for width in [1, 3, 5, 9] {
                let highest = UInt16.max >> (16 - bitDepth)
                let rows = (0..<3).map { row in
                    (0..<(width * colorType.channels)).map { index in
                        UInt16(truncatingIfNeeded: (row * 7 + index + 1) * 4681) & highest
                    }
                }
                let palette = colorType == .indexed ? Self.palette(1 << bitDepth) : nil
                let image = try Self.image(colorType, bitDepth, rows, palette: palette)
                let pixels = try image.rgba(of: UInt16.self)
                let again = try W3C.PNG.Image(pixels, colorType: colorType, bitDepth: Cardinal(UInt(bitDepth)))
                #expect(try again.rgba(of: UInt16.self) == pixels, "\(colorType) \(bitDepth) \(width)")
                if colorType != .indexed {
                    #expect(again.rawPixels == image.rawPixels, "\(colorType) \(bitDepth) \(width)")
                }
            }
        }
    }

    @Test
    func `Grey with alpha makes a picture`() throws {
        let pixels = try Raster<W3C.PNG.GrayscaleAlpha<UInt8>>(
            width: 2,
            height: 1,
            pixels: [.init(gray: 3, alpha: 4), .init(gray: 5)]
        )
        let image = try W3C.PNG.Image(pixels, colorType: .grayscaleAlpha, bitDepth: 8)
        #expect(image.samples == [3, 4, 5, 255])
        #expect(try image.grayscaleAlpha(of: UInt8.self) == pixels)
    }

    @Test
    func `Transparency is written as one transparent color or as the alphas of a palette`() throws {
        let pixels = try Raster<W3C.PNG.RGBA<UInt8>>(
            width: 3,
            height: 1,
            pixels: [.init(red: 1, green: 1, blue: 1), .init(red: 0, green: 0, blue: 0, alpha: 0), .init(red: 1, green: 1, blue: 1)]
        )
        #expect(try W3C.PNG.Image(pixels, colorType: .grayscale, bitDepth: 8).metadata.transparency == .gray(0))
        #expect(try W3C.PNG.Image(pixels, colorType: .rgb, bitDepth: 8).metadata.transparency == .rgb(red: 0, green: 0, blue: 0))
        let indexed = try W3C.PNG.Image(pixels, colorType: .indexed, bitDepth: 1)
        #expect(indexed.metadata.transparency == .palette([Byte(0)]))
        #expect(indexed.samples == [1, 0, 1])
        #expect(try indexed.rgba(of: UInt8.self) == pixels)
        #expect(try W3C.PNG.parse(W3C.PNG.serialize(indexed)) == indexed)
    }

    private static func refusal(
        _ pixels: [W3C.PNG.RGBA<UInt8>],
        _ colorType: W3C.PNG.ColorType,
        _ bitDepth: Cardinal
    ) throws -> W3C.PNG.Conversion.Error? {
        let raster = try Raster(width: Cardinal(UInt(pixels.count)), height: 1, pixels: pixels)
        do throws(W3C.PNG.Conversion.Error) {
            _ = try W3C.PNG.Image(raster, colorType: colorType, bitDepth: bitDepth)
            return nil
        } catch {
            return error
        }
    }

    @Test
    func `A color the picture cannot state is refused with its place`() throws {
        let black = W3C.PNG.RGBA<UInt8>(red: 0, green: 0, blue: 0)
        let clear = W3C.PNG.RGBA<UInt8>(red: 0, green: 0, blue: 0, alpha: 0)
        let white = W3C.PNG.RGBA<UInt8>(red: 255, green: 255, blue: 255)
        let gone = W3C.PNG.RGBA<UInt8>(red: 255, green: 255, blue: 255, alpha: 0)
        let red = W3C.PNG.RGBA<UInt8>(red: 255, green: 0, blue: 0)
        let half = W3C.PNG.RGBA<UInt8>(red: 0, green: 0, blue: 0, alpha: 128)
        let dim = W3C.PNG.RGBA<UInt8>(red: 9, green: 9, blue: 9)
        #expect(try Self.refusal([black, red], .grayscale, 8) == .color(x: 1, y: 0))
        #expect(try Self.refusal([black, red], .grayscaleAlpha, 8) == .color(x: 1, y: 0))
        #expect(try Self.refusal([black, dim], .grayscale, 4) == .depth(x: 1, y: 0))
        #expect(try Self.refusal([dim], .indexed, 8) == nil)
        #expect(try Self.refusal([half], .rgb, 8) == .alpha(x: 0, y: 0))
        #expect(try Self.refusal([clear, gone], .rgb, 8) == .transparentColor(x: 1, y: 0))
        #expect(try Self.refusal([clear, black], .grayscale, 8) == .transparentColor(x: 1, y: 0))
        #expect(try Self.refusal([black, white, red], .indexed, 1) == .colors)
        #expect(try Self.refusal([black], .rgba, 4) == .image(.bitDepth))
        #expect(try Self.refusal([], .rgba, 8) == .image(.dimensions))
    }

    @Test(arguments: [Cardinal(UInt(Int.max)), 1])
    func `A raster without rows is refused at any width`(width: Cardinal) throws {
        let raster = try Raster<W3C.PNG.RGBA<UInt8>>(width: width, height: 0, pixels: [])
        #expect(throws: W3C.PNG.Conversion.Error.image(.dimensions)) {
            try W3C.PNG.Image(raster, colorType: .rgba, bitDepth: 8)
        }
    }

    @Test
    func `Metadata that do not fit the picture made of pixels are refused`() throws {
        let raster = try Raster<W3C.PNG.RGBA<UInt8>>(width: 1, height: 1, pixels: [.init(red: 0, green: 0, blue: 0)])
        var metadata = W3C.PNG.Metadata()
        metadata.histogram = .init(frequencies: [1])
        #expect(throws: W3C.PNG.Conversion.Error.image(.metadata(.hIST))) {
            try W3C.PNG.Image(raster, colorType: .rgb, bitDepth: 8, metadata: metadata)
        }
    }

    @Test
    func `Alpha is multiplied in and taken out again by W3C Compositing without losing a sample`() {
        func restores(_ sample: Int, _ alpha: Int, of maximum: Int) -> Bool {
            let straight = W3C.Compositing.Straight<Double>(
                color: .init(gray: Double(sample) / Double(maximum)),
                alpha: Double(alpha) / Double(maximum)
            )
            let back = W3C.Compositing.Straight(W3C.Compositing.Premultiplied(straight))
            return Int((back.color.red * Double(maximum)).rounded()) == sample
        }
        #expect((1...255).allSatisfy { alpha in (0...255).allSatisfy { restores($0, alpha, of: 255) } })
        #expect([1, 2, 255, 32768, 65535].allSatisfy { alpha in (0...65535).allSatisfy { restores($0, alpha, of: 65535) } })
    }
}
