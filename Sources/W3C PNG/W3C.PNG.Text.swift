internal import Byte
internal import IETF_RFC_1950
public import W3C

extension W3C.PNG {

    public struct Text: Sendable, Hashable {

        public let keyword: Keyword

        public let string: String

        public let form: Form

        public let compression: Compression

        public init?(keyword: Keyword, string: String, form: Form, compression: Compression = .none) {
            guard form.holds(string), Self.fits(string, form: form, compression: compression, in: Budget(UInt(Int32.max))) else { return nil }
            self.keyword = keyword
            self.string = string
            self.form = form
            self.compression = compression
        }
    }
}

extension W3C.PNG.Text {

    static func fits(_ string: String, form: Form, compression: Compression, in room: consuming W3C.PNG.Budget) -> Bool {
        let (names, count) =
            switch form {
            case .latin: (0, string.utf8.count { $0 & 0xC0 != 0x80 })

            case .international(let language, let keyword):
                ((language?.string.utf8.count ?? 0) &+ keyword.utf8.count, string.utf8.count)
            }
        return room.spend(W3C.PNG.Keyword.limit + 5) && room.spend(names)
            && (compression == .zlib ? room.spend(compressing: count) : room.spend(count))
    }
}

extension W3C.PNG.Text {

    init?(parsing data: ArraySlice<Byte>, kind: W3C.PNG.Chunk.Kind, budget: inout W3C.PNG.Budget) {
        guard let (keyword, rest) = W3C.PNG.Keyword.prefix(of: data) else { return nil }
        switch kind {
        case .zTXt:
            guard rest.first == Byte(0), let text = W3C.PNG.inflated(rest.dropFirst(), budget: &budget) else { return nil }
            self.init(keyword: keyword, string: W3C.PNG.string(latin: text), form: .latin, compression: .zlib)

        case .iTXt:
            self.init(international: rest, keyword: keyword, budget: &budget)

        default:
            self.init(keyword: keyword, string: W3C.PNG.string(latin: rest), form: .latin)
        }
    }

    private init?(international data: ArraySlice<Byte>, keyword: W3C.PNG.Keyword, budget: inout W3C.PNG.Budget) {
        guard
            let flag = data.first, let compression = Compression(rawValue: flag.underlying),
            let method = data.dropFirst().first, compression == .none || method == Byte(0)
        else { return nil }
        let fields = data.dropFirst(2).split(separator: Byte(0), maxSplits: 2, omittingEmptySubsequences: false)
        guard
            fields.count == 3,
            let text = compression == .zlib ? W3C.PNG.inflated(fields[2], budget: &budget) : Array(fields[2]),
            let tag = String(validating: fields[0].lazy.map({ $0.underlying }), as: UTF8.self),
            let language = tag.isEmpty ? .some(nil) : Language(tag).map(Optional.some),
            let translation = String(validating: fields[1].lazy.map({ $0.underlying }), as: UTF8.self),
            let string = String(validating: text.lazy.map({ $0.underlying }), as: UTF8.self)
        else { return nil }
        self.init(
            keyword: keyword,
            string: string,
            form: .international(language: language, keyword: translation),
            compression: compression
        )
    }
}

extension W3C.PNG.Text {

    var kind: W3C.PNG.Chunk.Kind {
        switch (form, compression) {
        case (.latin, .none): .tEXt
        case (.latin, .zlib): .zTXt
        case (.international, _): .iTXt
        }
    }

    func data(level: IETF.RFC.`1951`.Level) -> [Byte] {
        var data = keyword.terminated
        let text: [Byte]
        switch form {
        case .latin:
            if compression == .zlib { data.append(Byte(0)) }
            text = W3C.PNG.latin(string)

        case .international(let language, let translation):
            data.append(compression.byte)
            data.append(Byte(0))
            for field in [language?.string ?? "", translation] {
                data.append(contentsOf: field.utf8.lazy.map { Byte($0) })
                data.append(Byte(0))
            }
            text = [Byte](utf8: string)
        }
        return data + (compression == .zlib ? IETF.RFC.`1950`.compress(text, level: level) : text)
    }
}
