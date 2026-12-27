public import Byte
internal import IETF_RFC_1950
public import W3C

extension W3C.PNG {

    public struct ICCProfile: Sendable, Hashable {

        public var name: Keyword

        public var bytes: [Byte]

        public init(name: Keyword, bytes: [Byte]) {
            self.name = name
            self.bytes = bytes
        }
    }
}

extension W3C.PNG.ICCProfile {

    init?(parsing data: ArraySlice<Byte>, budget: inout W3C.PNG.Budget) {
        guard
            let (name, rest) = W3C.PNG.Keyword.prefix(of: data), rest.first == Byte(0),
            let bytes = W3C.PNG.inflated(rest.dropFirst(), budget: &budget)
        else { return nil }
        self.init(name: name, bytes: bytes)
    }

    var fits: Bool {
        var room = W3C.PNG.Budget(UInt(Int32.max))
        return room.spend(W3C.PNG.Keyword.limit + 2) && room.spend(compressing: bytes.count)
    }

    func data(level: IETF.RFC.`1951`.Level) -> [Byte] {
        name.terminated + [Byte(0)] + IETF.RFC.`1950`.compress(bytes, level: level)
    }
}
