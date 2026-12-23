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

    init?(parsing data: ArraySlice<Byte>) {
        guard
            let (name, rest) = W3C.PNG.Keyword.prefix(of: data),
            let first = rest.first, let depth = Depth(rawValue: first.underlying)
        else { return nil }
        let body = rest.dropFirst()
        let size = depth.byteCount
        let length = size * 4 + 2
        guard body.count.isMultiple(of: length) else { return nil }
        let entries = stride(from: body.startIndex, to: body.endIndex, by: length).map { start in
            let sample = { (index: Int) in
                UInt16(W3C.PNG.unsigned(body[(start + index * size)..<(start + (index + 1) * size)]))
            }
            return Entry(
                red: sample(0),
                green: sample(1),
                blue: sample(2),
                alpha: sample(3),
                frequency: UInt16(W3C.PNG.unsigned(body[(start + size * 4)..<(start + length)]))
            )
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
