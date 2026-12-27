internal import Binary
public import Byte
import CRC
public import Cardinal
public import IETF_RFC_1950
public import W3C

extension W3C.PNG {

    public struct Encoder: Sendable {

        private let layout: Layout

        public let interlacing: Interlacing

        private let palette: [PaletteEntry]?

        private let cicp: CICP?

        private let sRGB: Intent?

        private let gamma: Gamma?

        private let metadata: Metadata

        private let level: IETF.RFC.`1951`.Level

        private let fixed: Filter?

        private let chunkLength: UInt32

        private var passes: ArraySlice<Size>

        private var compressor: IETF.RFC.`1950`.Compressor

        private var row = 0

        private var isStarted = false

        private var previous: [Byte] = []

        private var best: [Byte] = []

        private var attempt: [Byte] = []

        private var filtered: [Byte] = []

        private var compressed: [Byte] = []

        public init(
            width: Cardinal,
            height: Cardinal,
            colorType: ColorType,
            bitDepth: Cardinal,
            palette: [PaletteEntry]? = nil,
            cicp: CICP? = nil,
            sRGB: Intent? = nil,
            gamma: Gamma? = nil,
            metadata: Metadata = Metadata(),
            filter: Filter.Selection = .adaptive,
            level: IETF.RFC.`1951`.Level = .balanced,
            interlacing: Interlacing = .none
        ) throws(Image.Error) {
            let layout = try Layout(width: width, height: height, colorType: colorType, bitDepth: bitDepth)
            if let kind = metadata.misfit(layout, palette: palette) { throw kind == .plte ? .palette : .metadata(kind) }
            self.init(
                layout,
                palette: palette,
                cicp: cicp,
                sRGB: sRGB,
                gamma: gamma,
                metadata: metadata,
                filter: filter,
                level: level,
                interlacing: interlacing,
                chunkLength: 1 << 15
            )
        }

        init(
            _ layout: Layout,
            palette: [PaletteEntry]?,
            cicp: CICP?,
            sRGB: Intent?,
            gamma: Gamma?,
            metadata: Metadata,
            filter: Filter.Selection,
            level: IETF.RFC.`1951`.Level,
            interlacing: Interlacing,
            chunkLength: UInt32
        ) {
            self.layout = layout
            self.interlacing = interlacing
            self.palette = palette
            self.cicp = cicp
            self.sRGB = sRGB
            self.gamma = gamma
            self.metadata = metadata
            self.level = level
            self.chunkLength = chunkLength
            fixed =
                switch filter {
                case .fixed(let filter): filter
                case .adaptive: layout.colorType == .indexed || layout.bitDepth.count < 8 ? Filter.none : nil
                }
            switch interlacing {
            case .none:
                passes = [layout.size]

            case .adam7:
                passes = ArraySlice(Adam7.passes.compactMap { $0.size(of: layout.size) })
            }
            compressor = IETF.RFC.`1950`.Compressor(level: level)
        }
    }
}

extension W3C.PNG.Encoder {

    public var width: Int { layout.size.width }

    public var height: Int { layout.size.height }

    public var colorType: W3C.PNG.ColorType { layout.colorType }

    public var bitDepth: Int { layout.bitDepth.count }

    public var rowByteCount: Int? {
        passes.first.flatMap { Int(exactly: layout.rowLength($0)) }
    }

    public mutating func update<Row, Output>(
        _ row: Row,
        into output: inout Output
    ) throws(W3C.PNG.Image.Error)
    where
        Row: Swift::Collection,
        Row.Element == Byte,
        Output: RangeReplaceableCollection,
        Output.Element == Byte
    {
        let row = ArraySlice(row)
        guard let size = passes.first, row.count == layout.rowLength(size) else { throw .pixels }
        write(row, of: size, into: &output)
    }

    public consuming func finish<Output>(into output: inout Output) throws(W3C.PNG.Image.Error)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        guard passes.isEmpty else { throw .pixels }
        close(into: &output)
    }

    mutating func write<Output>(rows: ArraySlice<Byte>, of size: W3C.PNG.Size, into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        let scanline = layout.scanlineByteCount(size)
        var rest = rows
        while !rest.isEmpty {
            write(rest.prefix(scanline), of: size, into: &output)
            rest = rest.dropFirst(scanline)
        }
    }

    private mutating func write<Output>(_ current: ArraySlice<Byte>, of size: W3C.PNG.Size, into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        start(into: &output)
        filter(current, rows: size.height)
        if filtered.count >= Self.batch {
            compressor.update(filtered.prefix(Self.batch), into: &compressed)
            filtered.removeFirst(min(Self.batch, filtered.count))
            give(into: &output)
        }
        row += 1
        if row == size.height {
            row = 0
            passes = passes.dropFirst()
            previous.removeAll(keepingCapacity: true)
        }
    }

    consuming func close<Output>(into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        var last = compressor
        var compressed = compressed
        last.update(filtered, into: &compressed)
        last.finish(into: &compressed)
        var rest = compressed[...]
        while !rest.isEmpty {
            W3C.PNG.append(.idat, rest.prefix(Int(chunkLength)), to: &output)
            rest = rest.dropFirst(Int(chunkLength))
        }
        for chunk in metadata.chunks(at: .afterData) {
            W3C.PNG.append(chunk.kind, chunk.data, to: &output)
        }
        W3C.PNG.append(.iend, [], to: &output)
    }

    private static var batch: Int { 65536 }

    private mutating func give<Output>(into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        var rest = compressed[...]
        while rest.count >= chunkLength {
            W3C.PNG.append(.idat, rest.prefix(Int(chunkLength)), to: &output)
            rest = rest.dropFirst(Int(chunkLength))
        }
        let held = rest.count
        rest = []
        compressed.removeFirst(compressed.count - held)
    }

    private mutating func filter(_ current: ArraySlice<Byte>, rows: Int) {
        let bytesPerPixel = layout.bytesPerPixel
        let above = previous.isEmpty ? nil : previous[...]
        var chosen = W3C.PNG.Filter.none
        if let fixed {
            best.removeAll(keepingCapacity: true)
            best.reserveCapacity(current.count)
            fixed.apply(to: current, previous: above, bytesPerPixel: bytesPerPixel, into: &best)
            chosen = fixed
        } else {
            var lowest = Int.max
            for candidate in W3C.PNG.Filter.allCases {
                attempt.removeAll(keepingCapacity: true)
                attempt.reserveCapacity(current.count)
                candidate.apply(to: current, previous: above, bytesPerPixel: bytesPerPixel, into: &attempt)
                let sum = attempt.reduce(0) { $0 &+ Int(Int8(bitPattern: $1.underlying).magnitude) }
                if sum < lowest {
                    lowest = sum
                    chosen = candidate
                    swap(&best, &attempt)
                }
            }
        }
        if row == 0 {
            reserve(rows: rows, of: current.count + 1)
        }
        filtered.append(chosen.byte)
        filtered.append(contentsOf: best)
        previous.removeAll(keepingCapacity: true)
        previous.append(contentsOf: current)
    }

    private mutating func reserve(rows: Int, of length: Int) {
        filtered.reserveCapacity(length &* min(rows, Self.batch / max(length, 1) &+ 1))
    }

    private mutating func start<Output>(into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        guard !isStarted else { return }
        isStarted = true
        output.append(contentsOf: W3C.PNG.signature)

        var header: [Byte] = []
        layout.size.columns.bytes(into: &header, endianness: .big)
        layout.size.rows.bytes(into: &header, endianness: .big)
        header.append(layout.bitDepth.byte)
        header.append(colorType.byte)
        header.append(contentsOf: [Byte(0), Byte(0), interlacing.byte])
        W3C.PNG.append(.ihdr, header, to: &output)

        if let cicp {
            W3C.PNG.append(.cICP, [Byte(cicp.primaries), Byte(cicp.transfer), Byte(0), cicp.range.byte], to: &output)
        }
        if let sRGB {
            W3C.PNG.append(.sRGB, [sRGB.byte], to: &output)
        }
        if let gamma {
            W3C.PNG.append(.gAMA, gamma.scaled.bytes(endianness: .big), to: &output)
        }
        for chunk in metadata.colorChunks(level: level) {
            W3C.PNG.append(chunk.kind, chunk.data, to: &output)
        }
        if let palette {
            W3C.PNG.append(.plte, palette.flatMap { [$0.r, $0.g, $0.b] }, to: &output)
        }
        for chunk in metadata.imageChunks(level: level) {
            W3C.PNG.append(chunk.kind, chunk.data, to: &output)
        }
    }
}
