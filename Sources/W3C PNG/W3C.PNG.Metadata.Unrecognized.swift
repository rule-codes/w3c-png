public import W3C

extension W3C.PNG.Metadata {

    public struct Unrecognized: Sendable, Hashable {

        public let chunk: W3C.PNG.Chunk

        public let position: Position

        public init(chunk: W3C.PNG.Chunk, position: Position) {
            self.chunk = chunk
            self.position = position
        }
    }
}

extension W3C.PNG.Metadata.Unrecognized {

    func fits(palette: [W3C.PNG.PaletteEntry]?) -> Bool {
        chunk.kind.isAncillary && chunk.kind.placement == nil && (position != .beforePalette || palette != nil)
    }
}
