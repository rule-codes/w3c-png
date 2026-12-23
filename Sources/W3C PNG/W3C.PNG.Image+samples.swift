internal import Byte
public import W3C

extension W3C.PNG.Image {

    public var samples: [UInt16] {
        let perRow = width * colorType.channels
        var result: [UInt16] = []
        result.reserveCapacity(height * perRow)
        for row in 0..<height {
            for index in 0..<perRow {
                result.append(sample(row: row, at: index))
            }
        }
        return result
    }

    func sample(row: Int, at index: Int) -> UInt16 {
        let start = row * scanlineByteCount
        switch bitDepth {
        case 16:
            let high = start + index * 2
            return UInt16(rawPixels[high].underlying) << 8 | UInt16(rawPixels[high + 1].underlying)

        case 8:
            return UInt16(rawPixels[start + index].underlying)

        default:
            let bit = index * bitDepth
            let shift = 8 - bitDepth - bit % 8
            return UInt16((rawPixels[start + bit / 8].underlying >> shift) & UInt8((1 << bitDepth) - 1))
        }
    }
}
