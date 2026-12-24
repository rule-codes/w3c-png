public import Byte
public import W3C

extension W3C.PNG {

    public struct Pass: Sendable, Hashable {

        public let number: Int

        public let pixels: [Byte]
    }
}

extension W3C.PNG.Pass {

    public var columnStride: Int {
        [8, 4, 4, 2, 2, 1, 1][number - 1]
    }

    public var rowStride: Int {
        [8, 8, 4, 4, 2, 2, 1][number - 1]
    }
}
