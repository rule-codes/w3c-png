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
        switch number {
        case 1: 8
        case 2, 3: 4
        case 4, 5: 2
        default: 1
        }
    }

    public var rowStride: Int {
        switch number {
        case 1, 2: 8
        case 3, 4: 4
        case 5, 6: 2
        default: 1
        }
    }
}
