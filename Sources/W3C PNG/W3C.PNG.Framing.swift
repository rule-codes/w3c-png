internal import Byte
import CRC
import W3C

extension W3C.PNG {

    struct Framing {

        private(set) var isEnded = false

        private var step = Step.signature(ArraySlice(W3C.PNG.signature))

        private var held: [Byte] = []

        private var checksum = CRC<UInt32>(.v42)

        private var count = 0
    }
}

extension W3C.PNG.Framing {

    mutating func next(_ input: inout ArraySlice<Byte>) throws(W3C.PNG.ParseError) -> Event? {
        while !input.isEmpty {
            guard !isEnded else { throw .dataAfterIEND }
            switch step {
            case .signature(let missing):
                let expected = missing.prefix(input.count)
                guard input.starts(with: expected) else { throw .invalidSignature }
                input = input.dropFirst(expected.count)
                let rest = missing.dropFirst(expected.count)
                step = rest.isEmpty ? .header : .signature(rest)

            case .header:
                guard fill(8, from: &input) else { return nil }
                let declared = W3C.PNG.unsigned(held.prefix(4))
                guard declared <= UInt32(Int32.max) else { throw .invalidChunkLength(declared) }
                let code = W3C.PNG.unsigned(held.dropFirst(4))
                checksum = CRC<UInt32>(.v42)
                checksum.update(held.dropFirst(4))
                held.removeAll(keepingCapacity: true)
                step = declared == 0 ? .checksum(code: code, isEmpty: true) : .body(code: code, remaining: declared, isEmpty: false)
                return .start(code: code, length: Int(declared))

            case .body(let code, let remaining, let isEmpty):
                let piece = input.prefix(Int(remaining))
                input = input.dropFirst(piece.count)
                checksum.update(piece)
                let left = UInt32(truncatingIfNeeded: Int(remaining) - piece.count)
                step = left == 0 ? .checksum(code: code, isEmpty: isEmpty) : .body(code: code, remaining: left, isEmpty: isEmpty)
                return .body(piece)

            case .checksum(let code, let isEmpty):
                guard fill(4, from: &input) else { return nil }
                let stated = W3C.PNG.unsigned(held[...])
                held.removeAll(keepingCapacity: true)
                step = .header
                return .end(try close(code: code, stated: stated, isEmpty: isEmpty))
            }
        }
        return nil
    }

    func finish() throws(W3C.PNG.ParseError) {
        guard !isEnded else { return }
        switch step {
        case .signature: throw .invalidSignature
        case .header where held.isEmpty: throw count == 0 ? .missingIHDR : .missingIEND
        case .header, .body, .checksum: throw .truncatedChunk
        }
    }

    private mutating func close(
        code: UInt32,
        stated: UInt32,
        isEmpty: Bool
    ) throws(W3C.PNG.ParseError) -> W3C.PNG.Chunk.Kind {
        guard checksum.value == stated else { throw .crcMismatch }
        guard let kind = W3C.PNG.Chunk.Kind(code: code) else { throw .invalidChunkType(code) }
        let isFirst = count == 0
        guard isFirst == (kind == .ihdr) else { throw isFirst ? .missingIHDR : .duplicateChunk(.ihdr) }
        if kind == .iend {
            guard isEmpty else { throw .invalidChunk(.iend) }
            isEnded = true
        }
        count += 1
        return kind
    }

    private mutating func fill(_ length: Int, from input: inout ArraySlice<Byte>) -> Bool {
        let piece = input.prefix(max(length - held.count, 0))
        held.append(contentsOf: piece)
        input = input.dropFirst(piece.count)
        return held.count == length
    }
}
