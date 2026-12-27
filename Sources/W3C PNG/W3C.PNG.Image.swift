public import Byte
public import Cardinal
public import W3C

extension W3C.PNG {

    public struct Image: Sendable, Hashable {

        let layout: Layout

        public let rawPixels: [Byte]

        public let palette: [PaletteEntry]?

        public let cicp: CICP?

        public let sRGB: Intent?

        public let gamma: Gamma?

        public let metadata: Metadata

        public init(
            width: Cardinal,
            height: Cardinal,
            colorType: ColorType,
            bitDepth: Cardinal,
            rawPixels: [Byte],
            palette: [PaletteEntry]? = nil,
            cicp: CICP? = nil,
            sRGB: Intent? = nil,
            gamma: Gamma? = nil,
            metadata: Metadata = Metadata()
        ) throws(Error) {
            try self.init(
                Layout(width: width, height: height, colorType: colorType, bitDepth: bitDepth),
                rawPixels: rawPixels,
                palette: palette,
                cicp: cicp,
                sRGB: sRGB,
                gamma: gamma,
                metadata: metadata
            )
        }

        init(
            _ layout: Layout,
            rawPixels: [Byte],
            palette: [PaletteEntry]?,
            cicp: CICP?,
            sRGB: Intent?,
            gamma: Gamma?,
            metadata: Metadata
        ) throws(Error) {
            guard rawPixels.count == layout.byteCount else { throw .pixels }
            if let kind = metadata.misfit(layout, palette: palette) { throw kind == .plte ? .palette : .metadata(kind) }
            self.init(
                checked: layout,
                rawPixels: rawPixels,
                palette: palette,
                cicp: cicp,
                sRGB: sRGB,
                gamma: gamma,
                metadata: metadata
            )
        }

        init(
            checked layout: Layout,
            rawPixels: [Byte],
            palette: [PaletteEntry]?,
            cicp: CICP?,
            sRGB: Intent?,
            gamma: Gamma?,
            metadata: Metadata
        ) {
            self.layout = layout
            self.rawPixels = rawPixels
            self.palette = palette
            self.cicp = cicp
            self.sRGB = sRGB
            self.gamma = gamma
            self.metadata = metadata
        }
    }
}

extension W3C.PNG.Image {

    public var width: Int { layout.size.width }

    public var height: Int { layout.size.height }

    public var colorType: W3C.PNG.ColorType { layout.colorType }

    public var bitDepth: Int { layout.bitDepth.count }

    public var scanlineByteCount: Int { layout.scanlineByteCount }
}
