public import Cardinal
public import W3C

extension W3C.PNG {

    public struct Limit: Sendable, Hashable {

        public let width: Cardinal

        public let height: Cardinal

        public let size: Cardinal

        public init(
            width: Cardinal = Cardinal.max,
            height: Cardinal = Cardinal.max,
            size: Cardinal = Cardinal.max
        ) {
            self.width = width
            self.height = height
            self.size = size
        }
    }
}

extension W3C.PNG.Limit {

    public static let unbounded = Self()
}
