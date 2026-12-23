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
            guard color.isGray else { throw .color(x: x, y: y) }
            return W3C.PNG.GrayscaleAlpha(
                gray: Self.widen(color.red, from: maximum),
                alpha: Self.widen(color.alpha, from: maximum)
            )
        }
    }
}

extension W3C.PNG.Image {

    static func sampleMaximum(colorType: W3C.PNG.ColorType, bitDepth: Int) -> UInt16 {
        colorType == .indexed ? 255 : UInt16.max >> (16 - bitDepth)
    }

    private var sampleMaximum: UInt16 {
        Self.sampleMaximum(colorType: colorType, bitDepth: bitDepth)
    }

    private static func widen<Sample: W3C.PNG.Sample>(_ value: UInt16, from maximum: UInt16) -> Sample {
        Sample(truncatingIfNeeded: W3C.PNG.rescale(value, from: maximum, to: UInt16(truncatingIfNeeded: Sample.max)))
    }

    private func pixels<Pixel>(
        _ pixel: (Ordinal, Ordinal) throws(W3C.PNG.Conversion.Error) -> Pixel
    ) throws(W3C.PNG.Conversion.Error) -> Raster<Pixel> {
        try Raster(width: Cardinal(UInt(width)), height: Cardinal(UInt(height))) {
            x,
            y throws(W3C.PNG.Conversion.Error) in
            try pixel(x, y)
        }
    }

    private func color(x: Ordinal, y: Ordinal) throws(W3C.PNG.Conversion.Error) -> W3C.PNG.RGBA<UInt16> {
        let column = Int(bitPattern: x)
        let row = Int(bitPattern: y)
        let first = column * colorType.channels
        let opaque = sampleMaximum
        switch colorType {
        case .grayscale:
            let gray = sample(row: row, at: first)
            let alpha = metadata.transparency == .gray(gray) ? 0 : opaque
            return .init(red: gray, green: gray, blue: gray, alpha: alpha)

        case .rgb:
            let red = sample(row: row, at: first)
            let green = sample(row: row, at: first + 1)
            let blue = sample(row: row, at: first + 2)
            let isTransparent = metadata.transparency == .rgb(red: red, green: green, blue: blue)
            return .init(red: red, green: green, blue: blue, alpha: isTransparent ? 0 : opaque)

        case .indexed:
            let index = Int(sample(row: row, at: first))
            guard let palette, index < palette.count else {
                throw .index(UInt8(truncatingIfNeeded: index), x: x, y: y)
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
            let gray = sample(row: row, at: first)
            return .init(red: gray, green: gray, blue: gray, alpha: sample(row: row, at: first + 1))

        case .rgba:
            return .init(
                red: sample(row: row, at: first),
                green: sample(row: row, at: first + 1),
                blue: sample(row: row, at: first + 2),
                alpha: sample(row: row, at: first + 3)
            )
        }
    }
}
