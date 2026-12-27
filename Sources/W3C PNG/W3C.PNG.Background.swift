internal import Binary
internal import Byte
public import W3C

extension W3C.PNG {

    public enum Background: Sendable, Hashable {

        case gray(UInt16)

        case rgb(red: UInt16, green: UInt16, blue: UInt16)

        case index(UInt8)
    }
}

extension W3C.PNG.Background {

    init?(parsing data: ArraySlice<Byte>, colorType: W3C.PNG.ColorType, bitDepth: W3C.PNG.BitDepth) {
        switch colorType {
        case .grayscale, .grayscaleAlpha:
            guard let samples = W3C.PNG.samples(data, bitDepth: bitDepth), samples.count == 1 else { return nil }
            self = .gray(samples[0])

        case .rgb, .rgba:
            guard let samples = W3C.PNG.samples(data, bitDepth: bitDepth), samples.count == 3 else { return nil }
            self = .rgb(red: samples[0], green: samples[1], blue: samples[2])

        case .indexed:
            guard data.count == 1, let index = data.first else { return nil }
            self = .index(index.underlying)
        }
    }

    var data: [Byte] {
        switch self {
        case .gray(let value): value.bytes(endianness: .big)
        case .rgb(let red, let green, let blue): [red, green, blue].flatMap { $0.bytes(endianness: .big) }
        case .index(let index): [Byte(index)]
        }
    }

    func fits(colorType: W3C.PNG.ColorType, bitDepth: W3C.PNG.BitDepth, palette: [W3C.PNG.PaletteEntry]?) -> Bool {
        switch (self, colorType) {
        case (.gray(let value), .grayscale), (.gray(let value), .grayscaleAlpha): value <= bitDepth.maximum

        case (.rgb(let red, let green, let blue), .rgb), (.rgb(let red, let green, let blue), .rgba):
            max(red, green, blue) <= bitDepth.maximum

        case (.index(let index), .indexed): palette.map { Int(index) < $0.count } == true
        default: false
        }
    }
}
