internal import Byte
public import W3C

extension W3C.PNG {

    public enum SignificantBits: Sendable, Hashable {

        case gray(UInt8)

        case rgb(red: UInt8, green: UInt8, blue: UInt8)

        case grayAlpha(gray: UInt8, alpha: UInt8)

        case rgba(red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8)
    }
}

extension W3C.PNG.SignificantBits {

    init?(parsing data: ArraySlice<Byte>) {
        let bits = data.prefix(5).map({ $0.underlying })
        switch bits.count {
        case 1: self = .gray(bits[0])
        case 2: self = .grayAlpha(gray: bits[0], alpha: bits[1])
        case 3: self = .rgb(red: bits[0], green: bits[1], blue: bits[2])
        case 4: self = .rgba(red: bits[0], green: bits[1], blue: bits[2], alpha: bits[3])
        default: return nil
        }
    }

    private var bits: [UInt8] {
        switch self {
        case .gray(let gray): [gray]
        case .grayAlpha(let gray, let alpha): [gray, alpha]
        case .rgb(let red, let green, let blue): [red, green, blue]
        case .rgba(let red, let green, let blue, let alpha): [red, green, blue, alpha]
        }
    }

    var data: [Byte] { [Byte](bitPatterns: bits) }

    func fits(colorType: W3C.PNG.ColorType, bitDepth: W3C.PNG.BitDepth) -> Bool {
        let channels = colorType == .indexed ? 3 : colorType.channels
        let depth = colorType == .indexed ? W3C.PNG.BitDepth.eight : bitDepth
        return bits.count == channels && !bits.contains(0) && bits.allSatisfy { $0 <= depth.rawValue }
    }
}
