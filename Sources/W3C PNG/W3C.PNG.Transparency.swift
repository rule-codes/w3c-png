internal import Binary
public import Byte
public import W3C

extension W3C.PNG {

    public enum Transparency: Sendable, Hashable {

        case gray(UInt16)

        case rgb(red: UInt16, green: UInt16, blue: UInt16)

        case palette([Byte])
    }
}

extension W3C.PNG.Transparency {

    init?(parsing data: ArraySlice<Byte>, colorType: W3C.PNG.ColorType, bitDepth: W3C.PNG.BitDepth) {
        switch colorType {
        case .grayscale:
            guard let samples = W3C.PNG.samples(data, bitDepth: bitDepth), samples.count == 1 else { return nil }
            self = .gray(samples[0])

        case .rgb:
            guard let samples = W3C.PNG.samples(data, bitDepth: bitDepth), samples.count == 3 else { return nil }
            self = .rgb(red: samples[0], green: samples[1], blue: samples[2])

        case .indexed:
            self = .palette(Array(data))

        case .grayscaleAlpha, .rgba:
            return nil
        }
    }

    var data: [Byte] {
        switch self {
        case .gray(let value): value.bytes(endianness: .big)
        case .rgb(let red, let green, let blue): [red, green, blue].flatMap { $0.bytes(endianness: .big) }
        case .palette(let alphas): alphas
        }
    }

    func fits(colorType: W3C.PNG.ColorType, bitDepth: W3C.PNG.BitDepth, palette: [W3C.PNG.PaletteEntry]?) -> Bool {
        switch (self, colorType) {
        case (.gray(let value), .grayscale): value <= bitDepth.maximum
        case (.rgb(let red, let green, let blue), .rgb): max(red, green, blue) <= bitDepth.maximum
        case (.palette(let alphas), .indexed): !alphas.isEmpty && palette.map { alphas.count <= $0.count } == true
        default: false
        }
    }
}
