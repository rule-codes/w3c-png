internal import Byte
public import W3C

extension W3C.PNG.Text {

    public enum Compression: UInt8, Sendable, Hashable {

        case none = 0

        case zlib = 1
    }
}

extension W3C.PNG.Text.Compression {

    var byte: Byte {
        Byte(rawValue)
    }
}
