internal import Byte
public import W3C

extension W3C.PNG {

    public struct Keyword: Sendable, Hashable {

        public let string: String

        public init?(_ string: String) {
            var count = 0
            var previous: UInt32 = 0x20
            for scalar in string.unicodeScalars {
                guard scalar.value >= 0x20, scalar.value <= 0xFF, !(0x7F...0xA0).contains(scalar.value) else { return nil }
                guard scalar.value != 0x20 || previous != 0x20 else { return nil }
                previous = scalar.value
                count += 1
            }
            guard (1...79).contains(count), previous != 0x20 else { return nil }
            self.string = string
        }
    }
}

extension W3C.PNG.Keyword {

    static func prefix(of data: ArraySlice<Byte>) -> (keyword: Self, rest: ArraySlice<Byte>)? {
        guard let end = data.prefix(80).firstIndex(of: Byte(0)), let keyword = Self(W3C.PNG.string(latin: data[..<end])) else { return nil }
        return (keyword, data[(end + 1)...])
    }

    var terminated: [Byte] {
        (W3C.PNG.latin(string) ?? []) + [Byte(0)]
    }
}
