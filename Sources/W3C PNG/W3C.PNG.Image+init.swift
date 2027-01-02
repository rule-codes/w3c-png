internal import Byte
public import Cardinal
internal import Ordinal
public import Raster
public import W3C

extension W3C.PNG.Image {

    public init<Sample: W3C.PNG.Sample>(
        _ pixels: Raster<W3C.PNG.RGBA<Sample>>,
        colorType: W3C.PNG.ColorType,
        bitDepth: Cardinal,
        cicp: W3C.PNG.CICP? = nil,
        sRGB: W3C.PNG.Intent? = nil,
        gamma: W3C.PNG.Gamma? = nil,
        metadata: W3C.PNG.Metadata = W3C.PNG.Metadata()
    ) throws(W3C.PNG.Conversion.Error) {
        let layout: W3C.PNG.Layout
        do throws(W3C.PNG.Image.Error) {
            layout = try W3C.PNG.Layout(width: pixels.width, height: pixels.height, colorType: colorType, bitDepth: bitDepth)
        } catch {
            throw .image(error)
        }
        let width = layout.size.width
        let maximum = Self.sampleMaximum(colorType: colorType, bitDepth: layout.bitDepth)
        let colors = try Self.narrow(pixels.pixels, width: width, to: maximum)

        let samples: [UInt16]
        var palette: [W3C.PNG.PaletteEntry]?
        var metadata = metadata
        switch colorType {
        case .grayscale:
            try Self.requireGray(colors, width: width)
            let key = try Self.transparentColor(colors, width: width, opaque: maximum)
            metadata.transparency = key.map { .gray($0.red) }
            samples = colors.map({ $0.red })

        case .rgb:
            let key = try Self.transparentColor(colors, width: width, opaque: maximum)
            metadata.transparency = key.map { .rgb(red: $0.red, green: $0.green, blue: $0.blue) }
            samples = colors.flatMap { [$0.red, $0.green, $0.blue] }

        case .indexed:
            let table = try Self.table(colors, capacity: Int(layout.bitDepth.maximum) + 1)
            palette = table.entries.map {
                W3C.PNG.PaletteEntry(
                    r: Byte(UInt8(truncatingIfNeeded: $0.red)),
                    g: Byte(UInt8(truncatingIfNeeded: $0.green)),
                    b: Byte(UInt8(truncatingIfNeeded: $0.blue))
                )
            }
            let alphas = table.entries.prefix { $0.alpha != maximum }
            metadata.transparency =
                alphas.isEmpty ? nil : .palette(alphas.map { Byte(UInt8(truncatingIfNeeded: $0.alpha)) })
            samples = table.indices

        case .grayscaleAlpha:
            try Self.requireGray(colors, width: width)
            metadata.transparency = nil
            samples = colors.flatMap { [$0.red, $0.alpha] }

        case .rgba:
            metadata.transparency = nil
            samples = colors.flatMap { [$0.red, $0.green, $0.blue, $0.alpha] }
        }

        do throws(W3C.PNG.Image.Error) {
            try self.init(
                layout,
                rawPixels: Self.pack(samples, layout),
                palette: palette,
                cicp: cicp,
                sRGB: sRGB,
                gamma: gamma,
                metadata: metadata
            )
        } catch {
            throw .image(error)
        }
    }

    public init<Sample: W3C.PNG.Sample>(
        _ pixels: Raster<W3C.PNG.GrayscaleAlpha<Sample>>,
        colorType: W3C.PNG.ColorType,
        bitDepth: Cardinal,
        cicp: W3C.PNG.CICP? = nil,
        sRGB: W3C.PNG.Intent? = nil,
        gamma: W3C.PNG.Gamma? = nil,
        metadata: W3C.PNG.Metadata = W3C.PNG.Metadata()
    ) throws(W3C.PNG.Conversion.Error) {
        try self.init(
            pixels.map { W3C.PNG.RGBA(red: $0.gray, green: $0.gray, blue: $0.gray, alpha: $0.alpha) },
            colorType: colorType,
            bitDepth: bitDepth,
            cicp: cicp,
            sRGB: sRGB,
            gamma: gamma,
            metadata: metadata
        )
    }
}

extension W3C.PNG.Image {

    private static func position(_ offset: Int, width: Int) -> (x: Ordinal, y: Ordinal) {
        (Ordinal(UInt(bitPattern: offset % width)), Ordinal(UInt(bitPattern: offset / width)))
    }

    private static func narrow<Sample: W3C.PNG.Sample>(
        _ pixels: [W3C.PNG.RGBA<Sample>],
        width: Int,
        to maximum: UInt16
    ) throws(W3C.PNG.Conversion.Error) -> [W3C.PNG.RGBA<UInt16>] {
        let source = UInt16(truncatingIfNeeded: Sample.max)
        var result: [W3C.PNG.RGBA<UInt16>] = []
        result.reserveCapacity(pixels.count)
        for (offset, pixel) in pixels.enumerated() {
            let wide = pixel.map { UInt16(truncatingIfNeeded: $0) }
            let narrow = wide.map { W3C.PNG.rescale($0, from: source, to: maximum) }
            guard narrow.map({ W3C.PNG.rescale($0, from: maximum, to: source) }) == wide else {
                let (x, y) = position(offset, width: width)
                throw .depth(x: x, y: y)
            }
            result.append(narrow)
        }
        return result
    }

    private static func requireGray(
        _ colors: [W3C.PNG.RGBA<UInt16>],
        width: Int
    ) throws(W3C.PNG.Conversion.Error) {
        guard let offset = colors.firstIndex(where: { !$0.isGray }) else { return }
        let (x, y) = position(offset, width: width)
        throw .color(x: x, y: y)
    }

    private static func transparentColor(
        _ colors: [W3C.PNG.RGBA<UInt16>],
        width: Int,
        opaque: UInt16
    ) throws(W3C.PNG.Conversion.Error) -> W3C.PNG.RGBA<UInt16>? {
        var key: W3C.PNG.RGBA<UInt16>?
        for (offset, color) in colors.enumerated() where color.alpha != opaque {
            let (x, y) = position(offset, width: width)
            guard color.alpha == 0 else { throw .alpha(x: x, y: y) }
            guard key == nil || key == color else { throw .transparentColor(x: x, y: y) }
            key = color
        }
        guard let key else { return nil }
        let shown = W3C.PNG.RGBA(red: key.red, green: key.green, blue: key.blue, alpha: opaque)
        if let offset = colors.firstIndex(of: shown) {
            let (x, y) = position(offset, width: width)
            throw .transparentColor(x: x, y: y)
        }
        return key
    }

    private static func table(
        _ colors: [W3C.PNG.RGBA<UInt16>],
        capacity: Int
    ) throws(W3C.PNG.Conversion.Error) -> (entries: [W3C.PNG.RGBA<UInt16>], indices: [UInt16]) {
        var seen: Set<W3C.PNG.RGBA<UInt16>> = []
        var distinct: [W3C.PNG.RGBA<UInt16>] = []
        for color in colors where seen.insert(color).inserted {
            guard distinct.count < capacity else { throw .colors }
            distinct.append(color)
        }
        let entries = distinct.filter { $0.alpha != 255 } + distinct.filter { $0.alpha == 255 }
        var positions: [W3C.PNG.RGBA<UInt16>: UInt16] = [:]
        for (index, entry) in entries.enumerated() {
            positions[entry] = UInt16(truncatingIfNeeded: index)
        }
        return (entries, colors.compactMap { positions[$0] })
    }

    private static func pack(_ samples: [UInt16], _ layout: W3C.PNG.Layout) -> [Byte] {
        let bitDepth = layout.bitDepth
        if bitDepth == .sixteen {
            return samples.flatMap { [Byte(UInt8(truncatingIfNeeded: $0 >> 8)), Byte(UInt8(truncatingIfNeeded: $0))] }
        }
        if bitDepth == .eight {
            return samples.map { Byte(UInt8(truncatingIfNeeded: $0)) }
        }
        var result: [Byte] = []
        result.reserveCapacity(layout.size.height &* layout.scanlineByteCount)
        let perRow = layout.samplesPerRow
        var column = 0
        var free = 8
        var byte: UInt8 = 0
        for sample in samples {
            column &+= 1
            free &-= bitDepth.count
            byte |= UInt8(truncatingIfNeeded: sample) << free
            guard free == 0 || column == perRow else { continue }
            result.append(Byte(byte))
            byte = 0
            free = 8
            if column == perRow { column = 0 }
        }
        return result
    }
}
