internal import Byte
public import W3C

extension W3C.PNG.PixelDensity {

    public enum Unit: UInt8, Sendable, Hashable {

        case unknown = 0

        case metre = 1
    }
}

extension W3C.PNG.PixelDensity.Unit {

    var byte: Byte {
        Byte(rawValue)
    }
}
