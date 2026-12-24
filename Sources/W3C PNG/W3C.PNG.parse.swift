public import Byte
public import W3C

extension W3C.PNG {

    public static func parse(_ data: [Byte], limit: Limit = .unbounded) throws(ParseError) -> Image {
        var decoder = Decoder(limit: limit)
        var pixels: [Byte] = []
        try decoder.update(data) { event in
            switch event {
            case .header(let header) where header.interlacing == .none:
                let scanline = Image.scanlineByteCount(width: header.width, colorType: header.colorType, bitDepth: header.bitDepth)
                let size = header.height.multipliedReportingOverflow(by: scanline ?? 0)
                let reachable = data.count.multipliedReportingOverflow(by: 1032)
                pixels.reserveCapacity(min(size.overflow ? 0 : size.partialValue, reachable.overflow ? 0 : reachable.partialValue))

            case .row(let row) where row.pass == nil:
                pixels.append(contentsOf: row.bytes)

            case .header, .chunk, .data, .row, .pass, .end:
                break
            }
        }
        try decoder.finish()
        guard let header = decoder.header else { throw .missingIHDR }
        do throws(Image.Error) {
            return try Image(
                width: Cardinal(UInt(clamping: header.width)),
                height: Cardinal(UInt(clamping: header.height)),
                colorType: header.colorType,
                bitDepth: Cardinal(UInt(clamping: header.bitDepth)),
                rawPixels: header.interlacing == .none ? pixels : decoder.picture,
                palette: decoder.palette,
                cicp: decoder.cicp,
                sRGB: decoder.sRGB,
                gamma: decoder.gamma,
                metadata: decoder.metadata
            )
        } catch {
            throw ParseError(error, header: header)
        }
    }
}
