public import W3C

extension W3C.PNG.Decoder {

    public enum Event: Sendable, Hashable {

        case header(W3C.PNG.Header)

        case chunk(W3C.PNG.Chunk)

        case data

        case row(W3C.PNG.Row)

        case pass(W3C.PNG.Pass)

        case end
    }
}
