public import Byte
public import W3C

extension W3C.PNG {

    public struct Exif: Sendable, Hashable {

        public let bytes: [Byte]

        public init?(bytes: [Byte]) {
            guard bytes.count <= Chunk.limit else { return nil }
            switch W3C.PNG.unsigned(bytes.prefix(4)) {
            case 0x4949_2A00, 0x4D4D_002A: self.bytes = bytes
            default: return nil
            }
        }
    }
}
