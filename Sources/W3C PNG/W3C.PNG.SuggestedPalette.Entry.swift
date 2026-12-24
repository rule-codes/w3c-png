import Product_Macro
public import W3C

extension W3C.PNG.SuggestedPalette {

    @Memberwise
    public struct Entry: Sendable, Hashable {

        public var red: UInt16

        public var green: UInt16

        public var blue: UInt16

        public var alpha: UInt16

        public var frequency: UInt16
    }
}
