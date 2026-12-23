public import W3C

extension W3C.PNG {

    public struct RGBA<Sample: W3C.PNG.Sample>: Sendable, Hashable {

        public var red: Sample

        public var green: Sample

        public var blue: Sample

        public var alpha: Sample

        public init(red: Sample, green: Sample, blue: Sample, alpha: Sample = .max) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }
    }
}

extension W3C.PNG.RGBA {

    func map<Other: W3C.PNG.Sample>(_ transform: (Sample) -> Other) -> W3C.PNG.RGBA<Other> {
        .init(red: transform(red), green: transform(green), blue: transform(blue), alpha: transform(alpha))
    }

    var isGray: Bool { red == green && green == blue }
}
