public import W3C

extension W3C.PNG.Chunk {

    public struct Kind: Sendable, Hashable {

        let code: UInt32

        init?(code: UInt32) {
            guard (0..<4).allSatisfy({ (0x41...0x5A).contains((code >> ($0 * 8)) & 0xDF) }) else { return nil }
            self.code = code
        }

        private init(unchecked code: UInt32) {
            self.code = code
        }
    }
}

extension W3C.PNG.Chunk.Kind {

    public init?(_ name: String) {
        guard name.utf8.count == 4 else { return nil }
        self.init(code: name.utf8.reduce(0) { $0 << 8 | UInt32($1) })
    }

    public var name: String {
        var name = ""
        for shift in stride(from: 24, through: 0, by: -8) {
            name.unicodeScalars.append(Unicode.Scalar(UInt8(truncatingIfNeeded: code >> shift)))
        }
        return name
    }

    public var isAncillary: Bool { code & 0x2000_0000 != 0 }

    public var isPrivate: Bool { code & 0x0020_0000 != 0 }

    public var isReserved: Bool { code & 0x0000_2000 != 0 }

    public var isSafeToCopy: Bool { code & 0x0000_0020 != 0 }
}

extension W3C.PNG.Chunk.Kind {

    public static let ihdr = Self(unchecked: 0x4948_4452)

    public static let plte = Self(unchecked: 0x504C_5445)

    public static let idat = Self(unchecked: 0x4944_4154)

    public static let iend = Self(unchecked: 0x4945_4E44)

    public static let tRNS = Self(unchecked: 0x7452_4E53)

    public static let cHRM = Self(unchecked: 0x6348_524D)

    public static let gAMA = Self(unchecked: 0x6741_4D41)

    public static let iCCP = Self(unchecked: 0x6943_4350)

    public static let sBIT = Self(unchecked: 0x7342_4954)

    public static let sRGB = Self(unchecked: 0x7352_4742)

    public static let cICP = Self(unchecked: 0x6349_4350)

    public static let bKGD = Self(unchecked: 0x624B_4744)

    public static let hIST = Self(unchecked: 0x6849_5354)

    public static let pHYs = Self(unchecked: 0x7048_5973)

    public static let sPLT = Self(unchecked: 0x7350_4C54)

    public static let eXIf = Self(unchecked: 0x6558_4966)

    public static let tIME = Self(unchecked: 0x7449_4D45)

    public static let tEXt = Self(unchecked: 0x7445_5874)

    public static let zTXt = Self(unchecked: 0x7A54_5874)

    public static let iTXt = Self(unchecked: 0x6954_5874)
}

extension W3C.PNG.Chunk.Kind {

    var placement: W3C.PNG.Chunk.Placement? {
        switch self {
        case .cHRM, .gAMA, .iCCP, .sBIT, .sRGB, .cICP: .beforePalette
        case .tRNS, .bKGD, .hIST: .afterPalette
        case .pHYs, .sPLT, .eXIf: .beforeData
        case .tIME, .tEXt, .zTXt, .iTXt: .anywhere
        default: nil
        }
    }

    var repeats: Bool {
        switch self {
        case .sPLT, .tEXt, .zTXt, .iTXt: true
        default: false
        }
    }
}
