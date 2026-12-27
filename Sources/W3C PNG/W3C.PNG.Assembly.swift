internal import Byte
import W3C

extension W3C.PNG {

    struct Assembly {

        let header: Header

        var scanlines: Scanlines

        private(set) var palette: [PaletteEntry]?

        private(set) var cicp: CICP?

        private(set) var intent: Intent?

        private(set) var gamma: Gamma?

        private(set) var metadata = Metadata()

        private(set) var hasData = false

        private var isDataClosed = false

        private var seen: [Chunk.Kind] = []

        init(header: Header) {
            self.header = header
            scanlines = Scanlines(header)
        }
    }
}

extension W3C.PNG.Assembly {

    mutating func read(
        _ kind: W3C.PNG.Chunk.Kind,
        _ body: ArraySlice<Byte>,
        budget: inout W3C.PNG.Budget
    ) throws(W3C.PNG.ParseError) {
        isDataClosed = hasData
        switch kind {
        case .plte:
            try readPalette(body)

        default:
            guard kind.isAncillary else { throw .unknownCriticalChunk(kind) }
            guard let placement = kind.placement else { return keep(kind, body) }
            try check(kind, placement)
            guard readColor(kind, body) ?? metadata.read(kind, body, header: header, budget: &budget) else {
                throw budget.isExceeded ? .exceedsLimit : .invalidChunk(kind)
            }
        }
    }

    mutating func startData() throws(W3C.PNG.ParseError) {
        guard !isDataClosed else { throw .misplacedChunk(.idat) }
        if !hasData && header.colorType == .indexed && palette == nil { throw .missingPalette }
        hasData = true
    }

    private mutating func readPalette(_ body: ArraySlice<Byte>) throws(W3C.PNG.ParseError) {
        guard palette == nil else { throw .duplicateChunk(.plte) }
        guard !hasData else { throw .misplacedChunk(.plte) }
        if let early = seen.first(where: { $0.placement == .afterPalette }) { throw .misplacedChunk(early) }
        guard (3...768).contains(body.count), body.count.isMultiple(of: 3) else { throw .invalidPalette }

        var rest = body
        var entries: [W3C.PNG.PaletteEntry] = []
        entries.reserveCapacity(body.count / 3)
        while let r = rest.popFirst(), let g = rest.popFirst(), let b = rest.popFirst() {
            entries.append(W3C.PNG.PaletteEntry(r: r, g: g, b: b))
        }
        palette = entries
        metadata.unrecognized = metadata.unrecognized.map {
            W3C.PNG.Metadata.Unrecognized(chunk: $0.chunk, position: .beforePalette)
        }
    }

    private mutating func check(
        _ kind: W3C.PNG.Chunk.Kind,
        _ placement: W3C.PNG.Chunk.Placement
    ) throws(W3C.PNG.ParseError) {
        if !kind.repeats {
            guard !seen.contains(kind) else { throw .duplicateChunk(kind) }
            seen.append(kind)
        }
        let isPlaced =
            switch placement {
            case .beforePalette: palette == nil && !hasData
            case .afterPalette: !hasData && (palette != nil || (header.colorType != .indexed && kind != .hIST))
            case .beforeData: !hasData
            case .anywhere: true
            }
        guard isPlaced else { throw .misplacedChunk(kind) }
    }

    private mutating func keep(_ kind: W3C.PNG.Chunk.Kind, _ body: ArraySlice<Byte>) {
        metadata.unrecognized.append(
            W3C.PNG.Metadata.Unrecognized(
                chunk: W3C.PNG.Chunk(checked: kind, data: Array(body)),
                position: hasData ? .afterData : .beforeData
            )
        )
    }

    private mutating func readColor(_ kind: W3C.PNG.Chunk.Kind, _ body: ArraySlice<Byte>) -> Bool? {
        switch kind {
        case .cICP:
            cicp = W3C.PNG.CICP(parsing: body)
            return cicp != nil

        case .sRGB:
            intent = body.count == 1 ? body.first.flatMap { W3C.PNG.Intent(rawValue: $0.underlying) } : nil
            return intent != nil

        case .gAMA:
            gamma = body.count == 4 ? W3C.PNG.Gamma(scaled: W3C.PNG.unsigned(body)) : nil
            return gamma != nil

        default:
            return nil
        }
    }
}
