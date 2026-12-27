internal import Binary
internal import Byte
public import W3C

extension W3C.PNG {

    public struct SuggestedPalette: Sendable, Hashable {

        public let name: Keyword

        public let depth: Depth

        public let entries: [Entry]

        public init?(name: Keyword, depth: Depth, entries: [Entry]) {
            guard
                Self.fits(count: entries.count, depth: depth),
                entries.allSatisfy({ max($0.red, $0.green, $0.blue, $0.alpha) <= depth.maximum }),
                zip(entries, entries.dropFirst()).allSatisfy({ $0.frequency >= $1.frequency })
            else { return nil }
            self.name = name
            self.depth = depth
            self.entries = entries
        }
    }
}

extension W3C.PNG.SuggestedPalette {

    private static func fits(count: Int, depth: Depth) -> Bool {
        var room = W3C.PNG.Budget(UInt(Int32.max))
        return room.spend(W3C.PNG.Keyword.limit + 2) && room.spend(count &* depth.entryByteCount)
    }

    init?(parsing data: ArraySlice<Byte>) {
        guard
            let (name, rest) = W3C.PNG.Keyword.prefix(of: data),
            let first = rest.first, let depth = Depth(rawValue: first.underlying)
        else { return nil }
        let body = rest.dropFirst()
        let length = depth.entryByteCount
        guard body.count.isMultiple(of: length) else { return nil }
        var fields = body
        let field = { (size: UInt8) in
            let value = UInt16(truncatingIfNeeded: W3C.PNG.unsigned(fields.prefix(Int(size))))
            fields = fields.dropFirst(Int(size))
            return value
        }
        let size = depth.rawValue / 8
        let entries = (0..<(body.count / length)).map { _ in
            Entry(red: field(size), green: field(size), blue: field(size), alpha: field(size), frequency: field(2))
        }
        self.init(name: name, depth: depth, entries: entries)
    }

    var data: [Byte] {
        var data = name.terminated
        data.append(depth.byte)
        for entry in entries {
            for sample in [entry.red, entry.green, entry.blue, entry.alpha] {
                data.append(contentsOf: sample.bytes(endianness: .big).suffix(depth.byteCount))
            }
            data.append(contentsOf: entry.frequency.bytes(endianness: .big))
        }
        return data
    }
}
