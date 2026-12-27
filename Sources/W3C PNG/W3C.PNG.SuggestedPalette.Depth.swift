internal import Byte
public import W3C

extension W3C.PNG.SuggestedPalette {

    public enum Depth: UInt8, Sendable, Hashable {

        case eight = 8

        case sixteen = 16
    }
}

extension W3C.PNG.SuggestedPalette.Depth {

    var byte: Byte {
        Byte(rawValue)
    }

    var byteCount: Int {
        Int(rawValue / 8)
    }

    var entryByteCount: Int {
        byteCount * 4 + 2
    }

    var maximum: UInt16 {
        switch self {
        case .eight: 255
        case .sixteen: .max
        }
    }
}
