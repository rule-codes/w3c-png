internal import Binary
internal import Byte
import W3C

extension W3C.PNG {

    static func unsigned(_ bytes: ArraySlice<Byte>) -> UInt32 {
        bytes.reduce(0) { $0 << 8 | UInt32($1.underlying) }
    }

    static func samples(_ data: ArraySlice<Byte>, count: Int, bitDepth: Int) -> [UInt16]? {
        guard data.count == count * 2 else { return nil }
        let mask = UInt16.max >> (16 - bitDepth)
        return [UInt16](bytes: data, endianness: .big)?.map { $0 & mask }
    }
}
