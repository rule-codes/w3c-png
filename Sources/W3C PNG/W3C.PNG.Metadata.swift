internal import Byte
internal import IETF_RFC_1950
public import W3C

extension W3C.PNG {

    public struct Metadata: Sendable, Hashable {

        public var transparency: Transparency?

        public var chromaticities: Chromaticities?

        public var profile: ICCProfile?

        public var significantBits: SignificantBits?

        public var background: Background?

        public var histogram: Histogram?

        public var density: PixelDensity?

        public var suggestedPalettes: [SuggestedPalette] = []

        public var modified: Time?

        public var texts: [Text] = []

        public var exif: Exif?

        public var unrecognized: [Unrecognized] = []

        public init() {}
    }
}

extension W3C.PNG.Metadata {

    mutating func read(
        _ kind: W3C.PNG.Chunk.Kind,
        _ data: ArraySlice<Byte>,
        header: W3C.PNG.Header,
        budget: inout W3C.PNG.Budget
    ) -> Bool {
        switch kind {
        case .tRNS:
            transparency = W3C.PNG.Transparency(parsing: data, colorType: header.colorType, bitDepth: header.layout.bitDepth)
            return transparency != nil

        case .cHRM:
            chromaticities = W3C.PNG.Chromaticities(parsing: data)
            return chromaticities != nil

        case .iCCP:
            profile = W3C.PNG.ICCProfile(parsing: data, budget: &budget)
            return profile != nil

        case .sBIT:
            significantBits = W3C.PNG.SignificantBits(parsing: data)
            return significantBits != nil

        case .bKGD:
            background = W3C.PNG.Background(parsing: data, colorType: header.colorType, bitDepth: header.layout.bitDepth)
            return background != nil

        case .hIST:
            histogram = W3C.PNG.Histogram(parsing: data)
            return histogram != nil

        case .pHYs:
            density = W3C.PNG.PixelDensity(parsing: data)
            return density != nil

        case .sPLT:
            guard let palette = W3C.PNG.SuggestedPalette(parsing: data) else { return false }
            suggestedPalettes.append(palette)
            return true

        case .tIME:
            modified = W3C.PNG.Time(parsing: data)
            return modified != nil

        case .eXIf:
            exif = W3C.PNG.Exif(bytes: Array(data))
            return exif != nil

        default:
            guard let text = W3C.PNG.Text(parsing: data, kind: kind, budget: &budget) else { return false }
            texts.append(text)
            return true
        }
    }
}

extension W3C.PNG.Metadata {

    func misfit(_ layout: W3C.PNG.Layout, palette: [W3C.PNG.PaletteEntry]?) -> W3C.PNG.Chunk.Kind? {
        if !layout.fits(palette: palette) {
            return .plte
        }
        if let profile, !profile.fits {
            return .iCCP
        }
        let colorType = layout.colorType
        let bitDepth = layout.bitDepth
        if let transparency, !transparency.fits(colorType: colorType, bitDepth: bitDepth, palette: palette) {
            return .tRNS
        }
        if let background, !background.fits(colorType: colorType, bitDepth: bitDepth, palette: palette) {
            return .bKGD
        }
        if let significantBits, !significantBits.fits(colorType: colorType, bitDepth: bitDepth) {
            return .sBIT
        }
        if let histogram, histogram.frequencies.count != palette?.count {
            return .hIST
        }
        if Set(suggestedPalettes.map({ $0.name })).count != suggestedPalettes.count {
            return .sPLT
        }
        return unrecognized.first { !$0.fits(palette: palette) }?.chunk.kind
    }
}

extension W3C.PNG.Metadata {

    func colorChunks(level: IETF.RFC.`1951`.Level) -> [W3C.PNG.Chunk] {
        chunk(.iCCP, profile?.data(level: level)) + chunk(.cHRM, chromaticities?.data) + chunk(.sBIT, significantBits?.data)
            + chunks(at: .beforePalette)
    }

    func imageChunks(level: IETF.RFC.`1951`.Level) -> [W3C.PNG.Chunk] {
        var chunks = chunk(.tRNS, transparency?.data) + chunk(.bKGD, background?.data) + chunk(.hIST, histogram?.data)
        chunks += chunk(.pHYs, density?.data) + chunk(.eXIf, exif?.bytes) + chunk(.tIME, modified?.data)
        chunks += suggestedPalettes.map { W3C.PNG.Chunk(checked: .sPLT, data: $0.data) }
        chunks += texts.map { W3C.PNG.Chunk(checked: $0.kind, data: $0.data(level: level)) }
        return chunks + self.chunks(at: .beforeData)
    }

    func chunks(at position: Unrecognized.Position) -> [W3C.PNG.Chunk] {
        unrecognized.lazy.filter { $0.position == position }.map({ $0.chunk })
    }

    private func chunk(_ kind: W3C.PNG.Chunk.Kind, _ data: [Byte]?) -> [W3C.PNG.Chunk] {
        data.map { [W3C.PNG.Chunk(checked: kind, data: $0)] } ?? []
    }
}
