public import W3C

extension W3C.PNG.Text {

    public enum Form: Sendable, Hashable {

        case latin

        case international(language: Language?, keyword: String)
    }
}

extension W3C.PNG.Text.Form {

    func holds(_ string: String) -> Bool {
        guard !string.utf8.contains(0) else { return false }
        return switch self {
        case .latin: string.unicodeScalars.allSatisfy { $0.value <= 0xFF }
        case .international(_, let keyword): !keyword.utf8.contains(0)
        }
    }
}
