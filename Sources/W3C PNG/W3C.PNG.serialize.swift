internal import Binary
public import Byte
import CRC
public import IETF_RFC_1950
public import W3C

extension W3C.PNG {

    public static func serialize<Output>(
        _ image: Image,
        into output: inout Output,
        filter: Filter.Selection = .adaptive,
        level: IETF.RFC.`1951`.Level = .balanced,
        interlacing: Interlacing = .none
    ) where Output: RangeReplaceableCollection, Output.Element == Byte {
        output.append(contentsOf: signature)

        var header: [Byte] = []
        UInt32(image.width).bytes(into: &header, endianness: .big)
        UInt32(image.height).bytes(into: &header, endianness: .big)
        header.append(Byte(UInt8(image.bitDepth)))
        header.append(image.colorType.byte)
        header.append(contentsOf: [Byte(0), Byte(0), interlacing.byte])
        append(.ihdr, header, to: &output)

        if let cicp = image.cicp {
            append(.cICP, [Byte(cicp.primaries), Byte(cicp.transfer), Byte(0), cicp.range.byte], to: &output)
        }
        if let intent = image.sRGB {
            append(.sRGB, [intent.byte], to: &output)
        }
        if let gamma = image.gamma {
            append(.gAMA, gamma.scaled.bytes(endianness: .big), to: &output)
        }
        for chunk in image.metadata.colorChunks(level: level) {
            append(chunk.kind, chunk.data, to: &output)
        }
        if let palette = image.palette {
            append(.plte, palette.flatMap { [$0.r, $0.g, $0.b] }, to: &output)
        }

        for chunk in image.metadata.imageChunks(level: level) {
            append(chunk.kind, chunk.data, to: &output)
        }

        let compressed = IETF.RFC.`1950`.compress(scanlines(image, filter, interlacing), level: level)
        var start = compressed.startIndex
        repeat {
            let end = compressed.index(start, offsetBy: chunkLengthLimit, limitedBy: compressed.endIndex) ?? compressed.endIndex
            append(.idat, compressed[start..<end], to: &output)
            start = end
        } while start < compressed.endIndex

        for chunk in image.metadata.chunks(at: .afterData) {
            append(chunk.kind, chunk.data, to: &output)
        }
        append(.iend, [], to: &output)
    }

    public static func serialize(
        _ image: Image,
        filter: Filter.Selection = .adaptive,
        level: IETF.RFC.`1951`.Level = .balanced,
        interlacing: Interlacing = .none
    ) -> [Byte] {
        var output: [Byte] = []
        serialize(image, into: &output, filter: filter, level: level, interlacing: interlacing)
        return output
    }
}

extension W3C.PNG {

    static let signature: [Byte] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A].map(Byte.init(bitPattern:))

    static let chunkLengthLimit = Int(Int32.max)

    static func append<Output>(
        _ kind: Chunk.Kind,
        _ data: some Swift::Collection<Byte>,
        to output: inout Output
    ) where Output: RangeReplaceableCollection, Output.Element == Byte {
        var chunk: [Byte] = []
        chunk.reserveCapacity(data.count + 12)
        UInt32(data.count).bytes(into: &chunk, endianness: .big)
        kind.code.bytes(into: &chunk, endianness: .big)
        chunk.append(contentsOf: data)
        CRC<UInt32>.checksum(chunk[4...], .v42).bytes(into: &chunk, endianness: .big)
        output.append(contentsOf: chunk)
    }

    private static func scanlines(_ image: Image, _ selection: Filter.Selection, _ interlacing: Interlacing) -> [Byte] {
        let candidates: [Filter] =
            switch selection {
            case .fixed(let filter): [filter]
            case .adaptive: image.colorType == .indexed || image.bitDepth < 8 ? [.none] : Filter.allCases
            }
        let bytesPerPixel = (image.colorType.channels * image.bitDepth + 7) / 8

        var result: [Byte] = []
        result.reserveCapacity(image.rawPixels.count + image.height)
        switch interlacing {
        case .none:
            filter(image.rawPixels, scanline: image.scanlineByteCount, bytesPerPixel: bytesPerPixel, candidates, into: &result)

        case .adam7:
            for pass in Adam7.passes {
                guard let (pixels, scanline) = pass.extract(from: image) else { continue }
                filter(pixels, scanline: scanline, bytesPerPixel: bytesPerPixel, candidates, into: &result)
            }
        }
        return result
    }

    private static func filter(
        _ pixels: [Byte],
        scanline: Int,
        bytesPerPixel: Int,
        _ candidates: [Filter],
        into result: inout [Byte]
    ) {
        var best: [Byte] = []
        var attempt: [Byte] = []
        best.reserveCapacity(scanline)
        attempt.reserveCapacity(scanline)
        var previous: ArraySlice<Byte>?

        for row in stride(from: 0, to: pixels.count, by: scanline) {
            let current = pixels[row..<(row + scanline)]
            var chosen = candidates[0]
            var lowest = Int.max
            for candidate in candidates {
                attempt.removeAll(keepingCapacity: true)
                candidate.apply(to: current, previous: previous, bytesPerPixel: bytesPerPixel, into: &attempt)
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
            result.append(chosen.byte)
            result.append(contentsOf: best)
            previous = current
        }
    }
}
