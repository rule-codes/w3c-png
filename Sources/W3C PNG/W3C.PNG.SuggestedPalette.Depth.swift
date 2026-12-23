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
        switch self {
        case .eight: 1
        case .sixteen: 2
        }
    }

    var maximum: UInt16 {
        switch self {
        case .eight: 255
        case .sixteen: .max
        }
    }
}
