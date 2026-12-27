internal import Binary
internal import Byte
public import W3C

extension W3C.PNG {

    public struct Chromaticities: Sendable, Hashable {

        public var white: Point

        public var red: Point

        public var green: Point

        public var blue: Point

        public init(white: Point, red: Point, green: Point, blue: Point) {
            self.white = white
            self.red = red
            self.green = green
            self.blue = blue
        }
    }
}

extension W3C.PNG.Chromaticities {

    public static let sRGB = Self(
        white: Point(x: 31270, y: 32900),
        red: Point(x: 64000, y: 33000),
        green: Point(x: 30000, y: 60000),
        blue: Point(x: 15000, y: 6000)
    )
}

extension W3C.PNG.Chromaticities {

    init?(parsing data: ArraySlice<Byte>) {
        guard let values = [Int32](bytes: data, endianness: .big), values.count == 8 else { return nil }
        self.init(
            white: Point(x: values[0], y: values[1]),
            red: Point(x: values[2], y: values[3]),
            green: Point(x: values[4], y: values[5]),
            blue: Point(x: values[6], y: values[7])
        )
    }

    var data: [Byte] {
        [white, red, green, blue].flatMap { $0.x.bytes(endianness: .big) + $0.y.bytes(endianness: .big) }
    }
}
