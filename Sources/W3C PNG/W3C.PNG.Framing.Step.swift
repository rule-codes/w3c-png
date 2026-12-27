internal import Byte
import W3C

extension W3C.PNG.Framing {

    enum Step {

        case signature(ArraySlice<Byte>)

        case header

        case body(code: UInt32, remaining: UInt32, isEmpty: Bool)

        case checksum(code: UInt32, isEmpty: Bool)
    }
}
