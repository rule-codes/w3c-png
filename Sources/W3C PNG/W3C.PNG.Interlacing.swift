internal import Byte
public import W3C

extension W3C.PNG {

    public enum Interlacing: UInt8, Sendable, Hashable, CaseIterable {

        case none = 0

        case adam7 = 1
    }
}

extension W3C.PNG.Interlacing {

    var byte: Byte {
        Byte(rawValue)
    }
}
