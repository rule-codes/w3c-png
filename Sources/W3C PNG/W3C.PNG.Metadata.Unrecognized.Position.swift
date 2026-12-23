public import W3C

extension W3C.PNG.Metadata.Unrecognized {

    public enum Position: Sendable, Hashable {

        case beforePalette

        case beforeData

        case afterData
    }
}
