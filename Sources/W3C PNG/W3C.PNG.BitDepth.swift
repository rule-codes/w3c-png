internal import Byte
import W3C

extension W3C.PNG {

    enum BitDepth: UInt8, Sendable, Hashable {

        case one = 1

        case two = 2

        case four = 4

        case eight = 8

        case sixteen = 16
    }
}

extension W3C.PNG.BitDepth {

    var count: Int {
        Int(rawValue)
    }

    var maximum: UInt16 {
        switch self {
        case .one: 1
        case .two: 3
        case .four: 15
        case .eight: 255
        case .sixteen: .max
        }
    }

    var byte: Byte {
        Byte(rawValue)
    }
}
