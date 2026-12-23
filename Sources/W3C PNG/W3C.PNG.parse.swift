public import Byte
public import W3C

extension W3C.PNG {

    public static func parse(_ data: [Byte]) throws(ParseError) -> Image {

        var reader = try Reader(data)
        guard let first = try reader.next() else { throw .missingIHDR }
        let header = try Header(first.data)

        var assembly = Assembly(header: header)
        while let (kind, body) = try reader.next() {
            try assembly.read(kind, body)
        }
        guard assembly.hasData else { throw .missingIDAT }
        if header.colorType == .indexed && assembly.palette == nil {
            throw .missingPalette
        }

        var decompressed: [Byte] = []
        do throws(IETF.RFC.`1950`.Error) {
            try IETF.RFC.`1950`.decompress(assembly.data, into: &decompressed)
        } catch {
            throw .decompressionFailed
        }

        let rawPixels =
            switch header.interlacing {
            case .adam7:
                try deinterlace(
                    decompressed,
                    width: header.width,
                    height: header.height,
                    colorType: header.colorType,
                    bitDepth: header.bitDepth
                )

            case .none:
                try reverseFilters(
                    decompressed,
                    width: header.width,
                    height: header.height,
                    colorType: header.colorType,
                    bitDepth: header.bitDepth
                )
            }

        do throws(Image.Error) {
            return try Image(
                width: Cardinal(UInt(clamping: header.width)),
                height: Cardinal(UInt(clamping: header.height)),
                colorType: header.colorType,
                bitDepth: Cardinal(UInt(clamping: header.bitDepth)),
                rawPixels: rawPixels,
                palette: assembly.palette,
                cicp: assembly.cicp,
                sRGB: assembly.intent,
                gamma: assembly.gamma,
                metadata: assembly.metadata
            )
        } catch {
            switch error {
            case .dimensions: throw .invalidIHDR
            case .bitDepth: throw .unsupportedBitDepth(header.bitDepth)
            case .pixels: throw .invalidDataSize
            case .palette: throw .invalidPalette
            case .metadata(let kind): throw .invalidChunk(kind)
            }
        }
    }
}

extension W3C.PNG {

    private static func reverseFilters(
        _ data: [Byte],
        width: Int,
        height: Int,
        colorType: ColorType,
        bitDepth: Int
    ) throws(ParseError) -> [Byte] {
        let channels = colorType.channels
        let bitsPerPixel = channels * bitDepth
        let bytesPerPixel = (bitsPerPixel + 7) / 8
        let bitsPerScanline = width.multipliedReportingOverflow(by: bitsPerPixel)
        guard !bitsPerScanline.overflow else { throw .invalidDataSize }
        let scanlineBytes = (bitsPerScanline.partialValue + 7) / 8
        let scanlineWithFilter = scanlineBytes + 1

        let required = height.multipliedReportingOverflow(by: scanlineWithFilter)
        guard !required.overflow, data.count >= required.partialValue else {
            throw .invalidDataSize
        }

        var result: [Byte] = []
        result.reserveCapacity(height * scanlineBytes)

        var previousScanline = [Byte](repeating: Byte(0), count: scanlineBytes)

        for y in 0..<height {
            let scanlineStart = y * scanlineWithFilter
            let filterType = try Filter(data[scanlineStart])

            let rawScanline = Array(
                data[(scanlineStart + 1)..<(scanlineStart + scanlineWithFilter)]
            )
            let filteredScanline = applyReverseFilter(
                filterType,
                scanline: rawScanline,
                previous: previousScanline,
                bytesPerPixel: bytesPerPixel
            )

            result.append(contentsOf: filteredScanline)
            previousScanline = filteredScanline
        }

        return result
    }

    private static func applyReverseFilter(
        _ filter: Filter,
        scanline: [Byte],
        previous: [Byte],
        bytesPerPixel: Int
    ) -> [Byte] {
        var result = scanline
        guard filter != .none else { return result }
        for i in result.indices {
            let hasLeft = i >= bytesPerPixel
            let left = hasLeft ? result[i - bytesPerPixel].underlying : 0
            let aboveLeft = hasLeft ? previous[i - bytesPerPixel].underlying : 0
            let prediction = filter.prediction(left: left, above: previous[i].underlying, aboveLeft: aboveLeft)
            result[i] = Byte(result[i].underlying &+ prediction)
        }
        return result
    }
}

extension W3C.PNG {

    private static func scanlineByteCount(width: Int, bitsPerPixel: Int) throws(ParseError) -> Int {
        let bits = width.multipliedReportingOverflow(by: bitsPerPixel)
        guard !bits.overflow else { throw .invalidDataSize }
        return (bits.partialValue + 7) / 8
    }

    private static func deinterlace(
        _ data: [Byte],
        width: Int,
        height: Int,
        colorType: ColorType,
        bitDepth: Int
    ) throws(ParseError) -> [Byte] {
        let bitsPerPixel = colorType.channels * bitDepth
        let scanlineBytes = try scanlineByteCount(width: width, bitsPerPixel: bitsPerPixel)
        let total = height.multipliedReportingOverflow(by: scanlineBytes)
        guard !total.overflow else { throw .invalidDataSize }

        var result: [Byte] = []
        var offset = 0

        for pass in Adam7.passes {
            guard let (passWidth, passHeight) = pass.extent(width: width, height: height) else { continue }

            let passScanlineBytes = try scanlineByteCount(width: passWidth, bitsPerPixel: bitsPerPixel)
            let passSize = passHeight.multipliedReportingOverflow(by: passScanlineBytes + 1)
            guard !passSize.overflow, data.count - offset >= passSize.partialValue else {
                throw .invalidDataSize
            }

            if result.isEmpty {
                result = [Byte](repeating: Byte(0), count: total.partialValue)
            }

            let passPixels = try reverseFilters(
                Array(data[offset..<(offset + passSize.partialValue)]),
                width: passWidth,
                height: passHeight,
                colorType: colorType,
                bitDepth: bitDepth
            )
            offset += passSize.partialValue

            for passY in (0..<passHeight) {
                let targetRow = (pass.yStart + passY * pass.yStep) * scanlineBytes
                let sourceRow = passY * passScanlineBytes
                for passX in (0..<passWidth) {
                    Adam7.copy(
                        from: passPixels,
                        at: sourceRow,
                        index: passX,
                        to: &result,
                        at: targetRow,
                        index: pass.xStart + passX * pass.xStep,
                        bitsPerPixel: bitsPerPixel
                    )
                }
            }
        }

        return result
    }
}
