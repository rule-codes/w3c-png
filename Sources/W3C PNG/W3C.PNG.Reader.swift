internal import Byte
import CRC
import W3C

extension W3C.PNG {

    struct Reader {

        private let data: [Byte]

        private var offset = 8

        private var ended = false

        init(_ data: [Byte]) throws(W3C.PNG.ParseError) {
            guard data.starts(with: W3C.PNG.signature) else { throw .invalidSignature }
            self.data = data
        }
    }
}

extension W3C.PNG.Reader {

    mutating func next() throws(W3C.PNG.ParseError) -> (kind: W3C.PNG.Chunk.Kind, data: ArraySlice<Byte>)? {
        let isFirst = offset == 8
        let remaining = data.count - offset
        guard !ended else {
            guard remaining == 0 else { throw .dataAfterIEND }
            return nil
        }
        guard remaining > 0 else { throw isFirst ? .missingIHDR : .missingIEND }
        guard remaining >= 12 else { throw .truncatedChunk }

        let declared = W3C.PNG.unsigned(data[offset..<(offset + 4)])
        guard declared <= UInt32(Int32.max) else { throw .invalidChunkLength(declared) }
        let length = Int(declared)
        guard length <= remaining - 12 else { throw .truncatedChunk }

        let start = offset + 8
        let end = start + length
        guard CRC<UInt32>.checksum(data[(offset + 4)..<end], .v42) == W3C.PNG.unsigned(data[end..<(end + 4)]) else {
            throw .crcMismatch
        }
        let code = W3C.PNG.unsigned(data[(offset + 4)..<start])
        guard let kind = W3C.PNG.Chunk.Kind(code: code) else { throw .invalidChunkType(code) }

        guard isFirst == (kind == .ihdr) else { throw isFirst ? .missingIHDR : .duplicateChunk(.ihdr) }
        if kind == .iend {
            guard length == 0 else { throw .invalidChunk(.iend) }
            ended = true
        }
        offset = end + 4
        return (kind, data[start..<end])
    }
}
