public import W3C

extension W3C.PNG.SuggestedPalette {

    public struct Entry: Sendable, Hashable {

        public var red: UInt16

        public var green: UInt16

        public var blue: UInt16

        public var alpha: UInt16

        public var frequency: UInt16

        public init(red: UInt16, green: UInt16, blue: UInt16, alpha: UInt16, frequency: UInt16) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
            self.frequency = frequency
        }
    }
}
