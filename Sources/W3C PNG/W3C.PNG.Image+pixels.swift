internal import Byte
internal import Cardinal
internal import Ordinal
public import Raster
public import W3C

extension W3C.PNG.Image {

    public func rgba<Sample: W3C.PNG.Sample>(
        of _: Sample.Type = Sample.self
    ) throws(W3C.PNG.Conversion.Error) -> Raster<W3C.PNG.RGBA<Sample>> {
        let maximum = sampleMaximum
        return try pixels { x, y throws(W3C.PNG.Conversion.Error) in
            try color(x: x, y: y).map { Self.widen($0, from: maximum) }
        }
    }

    public func grayscaleAlpha<Sample: W3C.PNG.Sample>(
        of _: Sample.Type = Sample.self
    ) throws(W3C.PNG.Conversion.Error) -> Raster<W3C.PNG.GrayscaleAlpha<Sample>> {
        let maximum = sampleMaximum
        return try pixels { x, y throws(W3C.PNG.Conversion.Error) in
            let color = try color(x: x, y: y)
            guard color.isGray else { throw .color(x: Ordinal(UInt(bitPattern: x)), y: Ordinal(UInt(bitPattern: y))) }
            return W3C.PNG.GrayscaleAlpha(
                gray: Self.widen(color.red, from: maximum),
                alpha: Self.widen(color.alpha, from: maximum)
            )
        }
    }
}

extension W3C.PNG.Image {

    static func sampleMaximum(colorType: W3C.PNG.ColorType, bitDepth: W3C.PNG.BitDepth) -> UInt16 {
        colorType == .indexed ? 255 : bitDepth.maximum
    }

    private var sampleMaximum: UInt16 {
        Self.sampleMaximum(colorType: colorType, bitDepth: layout.bitDepth)
    }

    private static func widen<Sample: W3C.PNG.Sample>(_ value: UInt16, from maximum: UInt16) -> Sample {
        Sample(truncatingIfNeeded: W3C.PNG.rescale(value, from: maximum, to: UInt16(truncatingIfNeeded: Sample.max)))
    }

    private func pixels<Pixel>(
        _ pixel: (_ x: Int, _ y: Int) throws(W3C.PNG.Conversion.Error) -> Pixel
    ) throws(W3C.PNG.Conversion.Error) -> Raster<Pixel> {
        var pixels: [Pixel] = []
        pixels.reserveCapacity(width &* height)
        for y in 0..<height {
            for x in 0..<width {
                pixels.append(try pixel(x, y))
            }
        }
        do throws(Raster<Pixel>.Error) {
            return try Raster(width: Cardinal(layout.size.columns), height: Cardinal(layout.size.rows), pixels: pixels)
        } catch {
            throw .image(.pixels)
        }
    }

    private func color(x: Int, y: Int) throws(W3C.PNG.Conversion.Error) -> W3C.PNG.RGBA<UInt16> {
        let first = x &* colorType.channels
        let opaque = sampleMaximum
        switch colorType {
        case .grayscale:
            let gray = sample(row: y, at: first)
            let alpha = metadata.transparency == .gray(gray) ? 0 : opaque
            return .init(red: gray, green: gray, blue: gray, alpha: alpha)

        case .rgb:
            let red = sample(row: y, at: first)
            let green = sample(row: y, at: first &+ 1)
            let blue = sample(row: y, at: first &+ 2)
            let isTransparent = metadata.transparency == .rgb(red: red, green: green, blue: blue)
            return .init(red: red, green: green, blue: blue, alpha: isTransparent ? 0 : opaque)

        case .indexed:
            let index = Int(sample(row: y, at: first))
            guard let palette, index < palette.count else {
                throw .index(UInt8(truncatingIfNeeded: index), x: Ordinal(UInt(bitPattern: x)), y: Ordinal(UInt(bitPattern: y)))
            }
            let entry = palette[index]
            var alpha = opaque
            if case .palette(let alphas) = metadata.transparency, index < alphas.count {
                alpha = UInt16(alphas[index].underlying)
            }
            return .init(
                red: UInt16(entry.r.underlying),
                green: UInt16(entry.g.underlying),
                blue: UInt16(entry.b.underlying),
                alpha: alpha
            )

        case .grayscaleAlpha:
            let gray = sample(row: y, at: first)
            return .init(red: gray, green: gray, blue: gray, alpha: sample(row: y, at: first &+ 1))

        case .rgba:
            return .init(
                red: sample(row: y, at: first),
                green: sample(row: y, at: first &+ 1),
                blue: sample(row: y, at: first &+ 2),
                alpha: sample(row: y, at: first &+ 3)
            )
        }
    }
}
