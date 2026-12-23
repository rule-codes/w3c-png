internal import Binary
internal import Byte
public import W3C

extension W3C.PNG {

    public struct PixelDensity: Sendable, Hashable {

        public let x: UInt32

        public let y: UInt32

        public let unit: Unit

        public init?(x: UInt32, y: UInt32, unit: Unit) {
            guard max(x, y) <= UInt32(Int32.max) else { return nil }
            self.x = x
            self.y = y
            self.unit = unit
        }
    }
}

extension W3C.PNG.PixelDensity {

    init?(parsing data: ArraySlice<Byte>) {
        guard data.count == 9, let last = data.last, let unit = Unit(rawValue: last.underlying) else { return nil }
        let middle = data.startIndex + 4
        self.init(x: W3C.PNG.unsigned(data[..<middle]), y: W3C.PNG.unsigned(data[middle..<(middle + 4)]), unit: unit)
    }

    var data: [Byte] {
        x.bytes(endianness: .big) + y.bytes(endianness: .big) + [unit.byte]
    }
}
