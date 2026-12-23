import Byte
import Testing

@testable import W3C_PNG

enum `W3C.PNG.Interlacing Tests` {}

extension `W3C.PNG.Interlacing Tests` {
    @Suite
    struct Adam7 {
        typealias Tests = `W3C.PNG.serialize Tests`

        private static func unpadded(_ image: W3C.PNG.Image) throws(W3C.PNG.Image.Error) -> W3C.PNG.Image {
            let used = (image.width * image.colorType.channels * image.bitDepth) % 8
            var pixels = image.rawPixels
            if used != 0 {
                for row in 1...image.height {
                    let last = row * image.scanlineByteCount - 1
                    pixels[last] = Byte(pixels[last].underlying & (0xFF << (8 - used)))
                }
            }
            return try W3C.PNG.Image(
                width: Cardinal(UInt(image.width)),
                height: Cardinal(UInt(image.height)),
                colorType: image.colorType,
                bitDepth: Cardinal(UInt(image.bitDepth)),
                rawPixels: pixels,
                palette: image.palette
            )
        }

        @Test(arguments: W3C.PNG.Interlacing.allCases)
        func `Every color type and bit depth reads back equal`(interlacing: W3C.PNG.Interlacing) throws {
            for (colorType, bitDepth) in Tests.formats {
                for (width, height) in Tests.sizes + [(2, 9), (8, 8), (5, 1)] {
                    let image = try Self.unpadded(Tests.image(colorType, bitDepth, width: width, height: height))
                    for selection in Tests.selections {
                        let file = W3C.PNG.serialize(image, filter: selection, interlacing: interlacing)
                        #expect(try W3C.PNG.Header(parsing: file).interlacing == interlacing)
                        #expect(try W3C.PNG.parse(file) == image)
                    }
                }
            }
        }

        @Test
        func `Pixels are written in the seven passes`() throws {
            let image = try W3C.PNG.Image(
                width: 8,
                height: 8,
                colorType: .grayscale,
                bitDepth: 8,
                rawPixels: (0..<64).map { Byte(UInt8($0)) }
            )
            let written = try Tests.scanlines(W3C.PNG.serialize(image, filter: .fixed(.none), interlacing: .adam7)).map(\.underlying)
            let passes: [[UInt8]] = [
                [0], [4], [32, 36], [2, 6], [34, 38], [16, 18, 20, 22], [48, 50, 52, 54],
                [1, 3, 5, 7], [17, 19, 21, 23], [33, 35, 37, 39], [49, 51, 53, 55],
                Array(8..<16), Array(24..<32), Array(40..<48), Array(56..<64),
            ]
            #expect(written == passes.flatMap { [0] + $0 })
        }
    }
}
