internal import Byte
public import W3C

extension W3C.PNG {

    public enum ColorType: UInt8, Sendable, Hashable {

        case grayscale = 0

        case rgb = 2

        case indexed = 3

        case grayscaleAlpha = 4

        case rgba = 6
    }
}

extension W3C.PNG.ColorType {

    public var channels: Int { Int(channelCount) }

    var channelCount: UInt8 {
        switch self {
        case .grayscale, .indexed: 1
        case .grayscaleAlpha: 2
        case .rgb: 3
        case .rgba: 4
        }
    }
}

extension W3C.PNG.ColorType {

    private var bitDepths: [W3C.PNG.BitDepth] {
        switch self {
        case .grayscale: [.one, .two, .four, .eight, .sixteen]
        case .rgb, .grayscaleAlpha, .rgba: [.eight, .sixteen]
        case .indexed: [.one, .two, .four, .eight]
        }
    }

    func bitDepth(_ count: Int) -> W3C.PNG.BitDepth? {
        bitDepths.first { $0.count == count }
    }
}

extension W3C.PNG.ColorType {

    var byte: Byte {
        Byte(rawValue)
    }
}
