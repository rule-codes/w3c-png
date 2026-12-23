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
        guard data.count == 7 else { return nil }
        let fields = data.suffix(5).map(\.underlying)
        self.init(
            year: UInt16(W3C.PNG.unsigned(data.prefix(2))),
            month: fields[0],
            day: fields[1],
            hour: fields[2],
            minute: fields[3],
            second: fields[4]
        )
    }

    var data: [Byte] {
        year.bytes(endianness: .big) + [month, day, hour, minute, second].map { Byte($0) }
    }
}
