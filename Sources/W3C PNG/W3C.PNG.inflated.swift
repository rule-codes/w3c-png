internal import Byte
internal import IETF_RFC_1950
import W3C

extension W3C.PNG {

    static func inflated(_ data: ArraySlice<Byte>, budget: inout Budget) -> [Byte]? {
        var decompressor = IETF.RFC.`1950`.Decompressor()
        var output: [Byte] = []
        var rest = data
        do throws(IETF.RFC.`1950`.Error) {
            while !rest.isEmpty {
                let piece = rest.prefix(inflationPiece)
                let count = output.count
                guard try decompressor.update(piece, into: &output) == piece.endIndex else { return nil }
                guard budget.spend(output.count - count) else { return nil }
                rest = rest.dropFirst(piece.count)
            }
            try decompressor.finish()
        } catch {
            return nil
        }
        return output
    }

    static var inflationPiece: Int { 4096 }
}
