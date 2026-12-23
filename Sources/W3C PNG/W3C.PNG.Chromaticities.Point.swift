public import W3C

extension W3C.PNG.Chromaticities {

    public struct Point: Sendable, Hashable {

        public var x: Int32

        public var y: Int32

        public init(x: Int32, y: Int32) {
            self.x = x
            self.y = y
        }
    }
}
