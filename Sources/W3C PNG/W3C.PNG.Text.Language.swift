public import W3C

extension W3C.PNG.Text {

    public struct Language: Sendable, Hashable {

        public let string: String

        public init?(_ string: String) {
            var length = 0
            var isFirst = true
            for byte in string.utf8 {
                if byte == 0x2D {
                    guard length > 0 else { return nil }
                    length = 0
                    isFirst = false
                } else {
                    length += 1
                    guard length <= 8, Self.isLetter(byte) || (!isFirst && (0x30...0x39).contains(byte)) else { return nil }
                }
            }
            guard length > 0 else { return nil }
            self.string = string
        }
    }
}

extension W3C.PNG.Text.Language {

    private static func isLetter(_ byte: UInt8) -> Bool {
        (0x41...0x5A).contains(byte & 0xDF)
    }
}
