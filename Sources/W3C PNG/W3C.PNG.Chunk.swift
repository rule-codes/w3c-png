public import Byte
public import W3C

extension W3C.PNG {

    public struct Chunk: Sendable, Hashable {

        public let kind: Kind

        public let data: [Byte]

        public init(kind: Kind, data: [Byte]) {
            self.kind = kind
            self.data = data
        }
    }
}

extension W3C.PNG {

    public static func chunks(_ data: [Byte]) throws(ParseError) -> [Chunk] {
        var reader = try Reader(data)
        var chunks: [Chunk] = []
        while let (kind, body) = try reader.next() {
            chunks.append(Chunk(kind: kind, data: Array(body)))
        }
        return chunks
    }

    public static func serialize<Output>(
        chunks: [Chunk],
        into output: inout Output
    ) where Output: RangeReplaceableCollection, Output.Element == Byte {
        output.append(contentsOf: signature)
        for chunk in chunks {
            append(chunk.kind, chunk.data, to: &output)
        }
    }
}
