internal import Byte
import CRC
import W3C

extension W3C.PNG.Framing {

    enum Event {

        case start(code: UInt32, length: Int)

        case body(ArraySlice<Byte>)

        case end(W3C.PNG.Chunk.Kind)
    }
}
