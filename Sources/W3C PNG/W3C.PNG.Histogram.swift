internal import Binary
internal import Byte
public import W3C

extension W3C.PNG {

    public struct Histogram: Sendable, Hashable {

        public var frequencies: [UInt16]

        public init(frequencies: [UInt16]) {
            self.frequencies = frequencies
        }
    }
}

extension W3C.PNG.Histogram {

    init?(parsing data: ArraySlice<Byte>) {
        guard let frequencies = [UInt16](bytes: data, endianness: .big) else { return nil }
        self.init(frequencies: frequencies)
    }

    var data: [Byte] { frequencies.flatMap { $0.bytes(endianness: .big) } }
}
