public import Ordinal
public import W3C

extension W3C.PNG.Conversion {

    public enum Error: Swift::Error, Sendable, Hashable {

        case index(UInt8, x: Ordinal, y: Ordinal)

        case color(x: Ordinal, y: Ordinal)

        case depth(x: Ordinal, y: Ordinal)

        case alpha(x: Ordinal, y: Ordinal)

        case transparentColor(x: Ordinal, y: Ordinal)

        case colors

        case image(W3C.PNG.Image.Error)
    }
}
