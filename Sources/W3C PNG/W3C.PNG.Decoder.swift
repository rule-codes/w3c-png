public import Byte
internal import Cardinal
internal import IETF_RFC_1950
public import W3C

extension W3C.PNG {

    public struct Decoder: Sendable {

        public let limit: Limit

        private var framing = Framing()

        private(set) var assembly: Assembly?

        private var decompressor = IETF.RFC.`1950`.Decompressor()

        private var inflated: [Byte] = []

        private var body: [Byte] = []

        private var isData = false

        private var deferred: ParseError?

        private var failure: ParseError?

        private var isComplete = false

        private var budget: Budget

        public init(limit: Limit = .unbounded) {
            self.limit = limit
            budget = Budget(UInt(limit.size))
        }
    }
}

extension W3C.PNG.Decoder {

    public var header: W3C.PNG.Header? { assembly?.header }

    public var palette: [W3C.PNG.PaletteEntry]? { assembly?.palette }

    public var cicp: W3C.PNG.CICP? { assembly?.cicp }

    public var sRGB: W3C.PNG.Intent? { assembly?.intent }

    public var gamma: W3C.PNG.Gamma? { assembly?.gamma }

    public var metadata: W3C.PNG.Metadata { assembly?.metadata ?? W3C.PNG.Metadata() }

    public mutating func update<Input>(
        _ input: Input,
        _ receive: (Event) -> Void
    ) throws(W3C.PNG.ParseError) where Input: Swift::Collection, Input.Element == Byte {
        if let failure { throw failure }
        var rest = ArraySlice(input)
        do throws(W3C.PNG.ParseError) {
            while let event = try framing.next(&rest) {
                switch event {
                case .start(let code, let length): try start(code: code, length: length, receive)
                case .body(let piece): try read(piece, receive)
                case .end(let kind): try end(kind, receive)
                }
            }
            if framing.isEnded && !isComplete {
                try complete()
                isComplete = true
                receive(.end)
            }
        } catch {
            failure = error
            throw error
        }
    }

    public func finish() throws(W3C.PNG.ParseError) {
        if let failure = failure ?? deferred { throw failure }
        try framing.finish()
    }

    private mutating func start(
        code: UInt32,
        length: Int,
        _ receive: (Event) -> Void
    ) throws(W3C.PNG.ParseError) {
        body = []
        isData = code == W3C.PNG.Chunk.Kind.idat.code
        guard isData else {
            let isHeader = code == W3C.PNG.Chunk.Kind.ihdr.code && length == 13
            guard isHeader || budget.spend(length) else { throw .exceedsLimit }
            return
        }
        let isFirst = assembly?.hasData == false
        do throws(W3C.PNG.ParseError) {
            try assembly?.startData()
        } catch {
            deferred = error
            return
        }
        if isFirst { receive(.data) }
    }

    private mutating func read(
        _ piece: ArraySlice<Byte>,
        _ receive: (Event) -> Void
    ) throws(W3C.PNG.ParseError) {
        guard isData else {
            body.append(contentsOf: piece)
            return
        }
        guard assembly != nil, deferred == nil else { return }
        var rest = piece
        while !rest.isEmpty {
            let part = rest.prefix(W3C.PNG.inflationPiece)
            rest = rest.dropFirst(part.count)
            inflated.removeAll(keepingCapacity: true)
            do throws(IETF.RFC.`1950`.Error) {
                guard try decompressor.update(part, into: &inflated) == part.endIndex else {
                    deferred = .decompressionFailed
                    return
                }
            } catch {
                deferred = .decompressionFailed
                return
            }
            do throws(W3C.PNG.ParseError) {
                try assembly?.scanlines.read(inflated, receive)
            } catch {
                deferred = error
                return
            }
        }
    }

    private mutating func end(
        _ kind: W3C.PNG.Chunk.Kind,
        _ receive: (Event) -> Void
    ) throws(W3C.PNG.ParseError) {
        if let deferred { throw deferred }
        switch kind {
        case .ihdr:
            let header = try W3C.PNG.Header(body[...])
            try judge(header)
            assembly = W3C.PNG.Assembly(header: header)
            receive(.header(header))

        case .idat, .iend:
            return

        default:
            try assembly?.read(kind, body[...], budget: &budget)
            receive(.chunk(W3C.PNG.Chunk(checked: kind, data: body)))
        }
    }

    private func judge(_ header: W3C.PNG.Header) throws(W3C.PNG.ParseError) {
        guard header.width <= Int(clamping: limit.width), header.height <= Int(clamping: limit.height) else {
            throw .exceedsLimit
        }
        let most = Int(clamping: limit.size)
        guard let size = header.layout.byteCount else { throw most == .max ? .invalidDataSize : .exceedsLimit }
        guard size <= most else { throw .exceedsLimit }
    }

    private func complete() throws(W3C.PNG.ParseError) {
        guard let assembly, assembly.hasData else { throw .missingIDAT }
        do throws(IETF.RFC.`1950`.Error) {
            try decompressor.finish()
        } catch {
            throw .decompressionFailed
        }
        guard assembly.scanlines.isComplete else { throw .invalidDataSize }
        if let kind = assembly.metadata.misfit(assembly.header.layout, palette: assembly.palette) {
            throw kind == .plte ? .invalidPalette : .invalidChunk(kind)
        }
    }
}
