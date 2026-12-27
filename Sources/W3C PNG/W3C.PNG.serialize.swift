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
        var encoder = Encoder(
            image.layout,
            palette: image.palette,
            cicp: image.cicp,
            sRGB: image.sRGB,
            gamma: image.gamma,
            metadata: image.metadata,
            filter: filter,
            level: level,
            interlacing: interlacing,
            chunkLength: UInt32(Int32.max)
        )
        switch interlacing {
        case .none:
            encoder.write(rows: image.rawPixels[...], of: image.layout.size, into: &output)

        case .adam7:
            for pass in Adam7.passes {
                guard let (pixels, size) = pass.extract(from: image) else { continue }
                encoder.write(rows: pixels[...], of: size, into: &output)
            }
        }
        encoder.close(into: &output)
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

    static func append<Output>(
        _ kind: Chunk.Kind,
        _ data: some Swift::Collection<Byte>,
        to output: inout Output
    ) where Output: RangeReplaceableCollection, Output.Element == Byte {
        var chunk: [Byte] = []
        chunk.reserveCapacity(data.count &+ 12)
        UInt32(truncatingIfNeeded: data.count).bytes(into: &chunk, endianness: .big)
        kind.code.bytes(into: &chunk, endianness: .big)
        chunk.append(contentsOf: data)
        CRC<UInt32>.checksum(chunk.dropFirst(4), .v42).bytes(into: &chunk, endianness: .big)
        output.append(contentsOf: chunk)
    }
}
