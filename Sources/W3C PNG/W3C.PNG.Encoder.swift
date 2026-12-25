internal import Binary
public import Byte
import CRC
public import Cardinal
public import IETF_RFC_1950
public import W3C

extension W3C.PNG {

    public struct Encoder: Sendable {

        public let width: Int

        public let height: Int

        public let colorType: ColorType

        public let bitDepth: Int

        public let interlacing: Interlacing

        private let palette: [PaletteEntry]?

        private let cicp: CICP?

        private let sRGB: Intent?

        private let gamma: Gamma?

        private let metadata: Metadata

        private let level: IETF.RFC.`1951`.Level

        private let candidates: [Filter]

        private let chunkLength: Int

        private let passes: [(width: Int, height: Int)]

        private var compressor: IETF.RFC.`1950`.Compressor

        private var pass = 0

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
            guard
                let width = Int(exactly: width), let height = Int(exactly: height),
                (1...Int(Int32.max)).contains(width), (1...Int(Int32.max)).contains(height)
            else {
                throw .dimensions
            }
            guard let bitDepth = Int(exactly: bitDepth), colorType.bitDepths.contains(bitDepth) else {
                throw .bitDepth
            }
            guard Image.scanlineByteCount(width: width, colorType: colorType, bitDepth: bitDepth) != nil else {
                throw .pixels
            }
            try Image.check(colorType: colorType, bitDepth: bitDepth, palette: palette, metadata: metadata)
            self.init(
                checked: (width, height),
                colorType: colorType,
                bitDepth: bitDepth,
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
            checked size: (width: Int, height: Int),
            colorType: ColorType,
            bitDepth: Int,
            palette: [PaletteEntry]?,
            cicp: CICP?,
            sRGB: Intent?,
            gamma: Gamma?,
            metadata: Metadata,
            filter: Filter.Selection,
            level: IETF.RFC.`1951`.Level,
            interlacing: Interlacing,
            chunkLength: Int
        ) {
            width = size.width
            height = size.height
            self.colorType = colorType
            self.bitDepth = bitDepth
            self.interlacing = interlacing
            self.palette = palette
            self.cicp = cicp
            self.sRGB = sRGB
            self.gamma = gamma
            self.metadata = metadata
            self.level = level
            self.chunkLength = chunkLength
            candidates =
                switch filter {
                case .fixed(let filter): [filter]
                case .adaptive: colorType == .indexed || bitDepth < 8 ? [.none] : Filter.allCases
                }
            switch interlacing {
            case .none:
                passes = [size]

            case .adam7:
                passes = Adam7.passes.compactMap { $0.extent(width: size.width, height: size.height) }
            }
            compressor = IETF.RFC.`1950`.Compressor(level: level)
        }
    }
}

extension W3C.PNG.Encoder {

    public var rowByteCount: Int? {
        guard pass < passes.count else { return nil }
        return (passes[pass].width * colorType.channels * bitDepth + 7) / 8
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
        guard row.count == rowByteCount else { throw .pixels }
        write(Array(row)[...], into: &output)
    }

    public consuming func finish<Output>(into output: inout Output) throws(W3C.PNG.Image.Error)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        guard rowByteCount == nil else { throw .pixels }
        close(into: &output)
    }

    mutating func write<Output>(_ current: ArraySlice<Byte>, into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        start(into: &output)
        filter(current)
        if filtered.count >= Self.batch {
            compressor.update(filtered[..<Self.batch], into: &compressed)
            filtered.removeFirst(Self.batch)
            give(into: &output)
        }
        row += 1
        if row == passes[pass].height {
            row = 0
            pass += 1
            previous.removeAll(keepingCapacity: true)
        }
    }

    consuming func close<Output>(into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        var last = compressor
        var compressed = compressed
        last.update(filtered, into: &compressed)
        last.finish(into: &compressed)
        var start = compressed.startIndex
        while start < compressed.endIndex {
            let end = compressed.index(start, offsetBy: chunkLength, limitedBy: compressed.endIndex) ?? compressed.endIndex
            W3C.PNG.append(.idat, compressed[start..<end], to: &output)
            start = end
        }
        for chunk in metadata.chunks(at: .afterData) {
            W3C.PNG.append(chunk.kind, chunk.data, to: &output)
        }
        W3C.PNG.append(.iend, [], to: &output)
    }

    private static var batch: Int { 1 << 16 }

    private mutating func give<Output>(into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        var start = compressed.startIndex
        while compressed.endIndex - start >= chunkLength {
            W3C.PNG.append(.idat, compressed[start..<(start + chunkLength)], to: &output)
            start += chunkLength
        }
        compressed.removeFirst(start)
    }

    private mutating func filter(_ current: ArraySlice<Byte>) {
        let bytesPerPixel = (colorType.channels * bitDepth + 7) / 8
        let above = previous.isEmpty ? nil : previous[...]
        var chosen = candidates[0]
        var lowest = Int.max
        for candidate in candidates {
            attempt.removeAll(keepingCapacity: true)
            attempt.reserveCapacity(current.count)
            candidate.apply(to: current, previous: above, bytesPerPixel: bytesPerPixel, into: &attempt)
            guard candidates.count > 1 else {
                swap(&best, &attempt)
                break
            }
            let sum = attempt.reduce(0) { $0 + Int(Int8(bitPattern: $1.underlying).magnitude) }
            if sum < lowest {
                lowest = sum
                chosen = candidate
                swap(&best, &attempt)
            }
        }
        if row == 0 {
            let length = current.count + 1
            filtered.reserveCapacity(length * min(passes[pass].height, Self.batch / length + 1))
        }
        filtered.append(chosen.byte)
        filtered.append(contentsOf: best)
        previous.removeAll(keepingCapacity: true)
        previous.append(contentsOf: current)
    }

    private mutating func start<Output>(into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        guard !isStarted else { return }
        isStarted = true
        output.append(contentsOf: W3C.PNG.signature)

        var header: [Byte] = []
        UInt32(width).bytes(into: &header, endianness: .big)
        UInt32(height).bytes(into: &header, endianness: .big)
        header.append(Byte(UInt8(bitDepth)))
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
