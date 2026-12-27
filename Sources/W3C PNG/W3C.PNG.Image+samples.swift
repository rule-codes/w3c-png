internal import Byte
public import W3C

extension W3C.PNG.Image {

    public var samples: [UInt16] {
        let perRow = layout.samplesPerRow
        var result: [UInt16] = []
        result.reserveCapacity(height &* perRow)
        for row in 0..<height {
            for index in 0..<perRow {
                result.append(sample(row: row, at: index))
            }
        }
        return result
    }

    func sample(row: Int, at index: Int) -> UInt16 {
        let bitDepth = layout.bitDepth.count
        let bit = index &* bitDepth
        let start = row &* scanlineByteCount &+ bit / 8
        let value = UInt16(rawPixels[start].underlying)
        return if bitDepth == 16 {
            value << 8 | UInt16(rawPixels[start &+ 1].underlying)
        } else {
            value >> (8 &- bitDepth &- bit % 8) & layout.bitDepth.maximum
        }
    }
}
