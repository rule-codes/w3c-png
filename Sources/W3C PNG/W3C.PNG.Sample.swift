public import W3C

extension W3C.PNG {

    public protocol Sample: FixedWidthInteger, UnsignedInteger, Sendable {}
}

extension UInt8: W3C.PNG.Sample {}

extension UInt16: W3C.PNG.Sample {}

extension W3C.PNG {

    static func rescale(_ value: UInt16, from input: UInt16, to output: UInt16) -> UInt16 {
        let doubled = 2 * UInt64(value) * UInt64(output) + UInt64(input)
        return UInt16(truncatingIfNeeded: doubled / (2 * UInt64(input)))
    }
}
