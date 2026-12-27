internal import Byte
import W3C

extension W3C.PNG {

    static func string(latin bytes: some Swift::Sequence<Byte>) -> String {
        var result = ""
        for byte in bytes {
            result.unicodeScalars.append(Unicode.Scalar(byte.underlying))
        }
        return result
    }

    static func latin(_ string: String) -> [Byte] {
        var bytes: [Byte] = []
        bytes.reserveCapacity(string.utf8.count)
        var lead: UInt8 = 0
        for byte in string.utf8 {
            if byte >= 0xC2 {
                lead = byte << 6
            } else {
                bytes.append(Byte(byte < 0x80 ? byte : lead | byte & 0x3F))
            }
        }
        return bytes
    }
}
