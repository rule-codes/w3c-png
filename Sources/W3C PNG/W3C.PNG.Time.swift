internal import Binary
internal import Byte
public import W3C

extension W3C.PNG {

    public struct Time: Sendable, Hashable {

        public let year: UInt16

        public let month: UInt8

        public let day: UInt8

        public let hour: UInt8

        public let minute: UInt8

        public let second: UInt8

        public init?(year: UInt16, month: UInt8, day: UInt8, hour: UInt8, minute: UInt8, second: UInt8) {
            guard (1...12).contains(month), (1...31).contains(day), hour <= 23, minute <= 59, second <= 60 else { return nil }
            self.year = year
            self.month = month
            self.day = day
            self.hour = hour
            self.minute = minute
            self.second = second
        }
    }
}

extension W3C.PNG.Time {

    init?(parsing data: ArraySlice<Byte>) {
        let fields = data.map({ $0.underlying })
        guard fields.count == 7 else { return nil }
        self.init(
            year: UInt16(fields[0]) << 8 | UInt16(fields[1]),
            month: fields[2],
            day: fields[3],
            hour: fields[4],
            minute: fields[5],
            second: fields[6]
        )
    }

    var data: [Byte] {
        year.bytes(endianness: .big) + [month, day, hour, minute, second].map { Byte($0) }
    }
}
