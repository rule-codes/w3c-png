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

    static func latin(_ string: String) -> [Byte]? {
        var bytes: [Byte] = []
        bytes.reserveCapacity(string.utf8.count)
        for scalar in string.unicodeScalars {
            guard scalar.value <= 0xFF else { return nil }
            bytes.append(Byte(UInt8(truncatingIfNeeded: scalar.value)))
        }
        return bytes
    }
}
