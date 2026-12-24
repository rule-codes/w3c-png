internal import Byte
import CRC
import W3C

extension W3C.PNG {

    struct Framing {

        private(set) var isEnded = false

        private var step = Step.signature(0)

        private var held: [Byte] = []

        private var checksum = CRC<UInt32>(.v42)

        private var count = 0
    }
}

extension W3C.PNG.Framing {

    private enum Step {

        case signature(Int)

        case header

        case body(code: UInt32, remaining: Int, isEmpty: Bool)

        case checksum(code: UInt32, isEmpty: Bool)
    }

    mutating func next(_ input: inout ArraySlice<Byte>) throws(W3C.PNG.ParseError) -> Event? {
        while !input.isEmpty {
            guard !isEnded else { throw .dataAfterIEND }
            switch step {
            case .signature(let matched):
                let expected = W3C.PNG.signature[matched...].prefix(input.count)
                guard input.starts(with: expected) else { throw .invalidSignature }
                input.removeFirst(expected.count)
                let total = matched + expected.count
                step = total == W3C.PNG.signature.count ? .header : .signature(total)

            case .header:
                guard fill(8, from: &input) else { return nil }
                let declared = W3C.PNG.unsigned(held[0..<4])
                guard declared <= UInt32(Int32.max) else { throw .invalidChunkLength(declared) }
                let code = W3C.PNG.unsigned(held[4..<8])
                checksum = CRC<UInt32>(.v42)
                checksum.update(held[4..<8])
                held.removeAll(keepingCapacity: true)
                let length = Int(declared)
                step = length == 0 ? .checksum(code: code, isEmpty: true) : .body(code: code, remaining: length, isEmpty: false)
                return .start(code: code, length: length)

            case .body(let code, let remaining, let isEmpty):
                let piece = input.prefix(remaining)
                input = input[piece.endIndex...]
                checksum.update(piece)
                let left = remaining - piece.count
                step = left == 0 ? .checksum(code: code, isEmpty: isEmpty) : .body(code: code, remaining: left, isEmpty: isEmpty)
                return .body(piece)

            case .checksum(let code, let isEmpty):
                guard fill(4, from: &input) else { return nil }
                let stated = W3C.PNG.unsigned(held[0..<4])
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
        let piece = input.prefix(length - held.count)
        held.append(contentsOf: piece)
        input = input[piece.endIndex...]
        return held.count == length
    }
}
