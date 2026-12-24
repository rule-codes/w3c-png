public import Byte
public import W3C

extension W3C.PNG {

    public struct Row: Sendable, Hashable {

        public let y: Int

        public let x: Int

        public let step: Int

        public let width: Int

        public let pass: Int?

        public let bytes: [Byte]
    }
}
