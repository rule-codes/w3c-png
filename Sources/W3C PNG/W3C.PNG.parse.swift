public import Byte
public import W3C

extension W3C.PNG {

    public static func parse(_ data: [Byte], limit: Limit = .unbounded) throws(ParseError) -> Image {
        var decoder = Decoder(limit: limit)
        var pixels: [Byte] = []
        try decoder.update(data) { event in
            switch event {
            case .header(let header):
                let size = header.layout.size.height &* header.layout.scanlineByteCount
                pixels.reserveCapacity(header.interlacing == .none ? min(size, data.count &* 1032) : 0)

            case .row(let row) where row.pass == nil:
                pixels.append(contentsOf: row.bytes)

            case .chunk, .data, .row, .pass, .end:
                break
            }
        }
        try decoder.finish()
        guard let assembly = decoder.assembly else { throw .missingIHDR }
        return Image(
            checked: assembly.header.layout,
            rawPixels: assembly.header.interlacing == .none ? pixels : assembly.scanlines.picture,
            palette: assembly.palette,
            cicp: assembly.cicp,
            sRGB: assembly.intent,
            gamma: assembly.gamma,
            metadata: assembly.metadata
        )
    }
}
