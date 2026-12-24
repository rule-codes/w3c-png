import W3C

extension W3C.PNG.ParseError {

    init(_ error: W3C.PNG.Image.Error, header: W3C.PNG.Header) {
        self =
            switch error {
            case .dimensions: .invalidIHDR
            case .bitDepth: .unsupportedBitDepth(header.bitDepth)
            case .pixels: .invalidDataSize
            case .palette: .invalidPalette
            case .metadata(let kind): .invalidChunk(kind)
            }
    }
}
