internal import Byte
internal import IETF_RFC_1950
import W3C

extension W3C.PNG {

    static func inflated(_ data: ArraySlice<Byte>, budget: inout Int) -> [Byte]? {
        var decompressor = IETF.RFC.`1950`.Decompressor()
        var output: [Byte] = []
        var rest = data
        do throws(IETF.RFC.`1950`.Error) {
            while !rest.isEmpty {
                let piece = rest.prefix(inflationPiece)
                guard try decompressor.update(piece, into: &output) == piece.endIndex else { return nil }
                guard output.count <= budget else {
                    budget = -1
                    return nil
                }
                rest = rest[piece.endIndex...]
            }
            try decompressor.finish()
        } catch {
            return nil
        }
        budget -= output.count
        return output
    }

    static let inflationPiece = 4096
}
