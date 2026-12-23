public import W3C

extension W3C.PNG {

    public struct GrayscaleAlpha<Sample: W3C.PNG.Sample>: Sendable, Hashable {

        public var gray: Sample

        public var alpha: Sample

        public init(gray: Sample, alpha: Sample = .max) {
            self.gray = gray
            self.alpha = alpha
        }
    }
}
