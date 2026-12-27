internal import Binary
internal import Byte
import W3C

extension W3C.PNG {

    static func unsigned(_ bytes: ArraySlice<Byte>) -> UInt32 {
        bytes.reduce(0) { $0 << 8 | UInt32($1.underlying) }
    }

    static func samples(_ data: ArraySlice<Byte>, bitDepth: BitDepth) -> [UInt16]? {
        [UInt16](bytes: data, endianness: .big)?.map { $0 & bitDepth.maximum }
    }
}
