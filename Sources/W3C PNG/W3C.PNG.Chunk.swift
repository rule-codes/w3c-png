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
        var framing = Framing()
        var rest = data[...]
        var chunks: [Chunk] = []
        var body: [Byte] = []
        while let event = try framing.next(&rest) {
            switch event {
            case .start: body = []
            case .body(let piece): body.append(contentsOf: piece)
            case .end(let kind): chunks.append(Chunk(kind: kind, data: body))
            }
        }
        try framing.finish()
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
