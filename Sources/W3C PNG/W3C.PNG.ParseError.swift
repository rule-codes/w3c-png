public import Byte
public import W3C

extension W3C.PNG {

    public enum ParseError: Swift::Error, Sendable, Hashable {

        case invalidSignature

        case missingIHDR

        case invalidIHDR

        case unsupportedColorType(Byte)

        case unsupportedBitDepth(Int)

        case missingIDAT

        case missingIEND

        case dataAfterIEND

        case decompressionFailed

        case invalidFilter(Byte)

        case invalidDataSize

        case missingPalette

        case invalidPalette

        case crcMismatch

        case truncatedChunk

        case invalidChunkLength(UInt32)

        case invalidChunkType(UInt32)

        case unknownCriticalChunk(Chunk.Kind)

        case misplacedChunk(Chunk.Kind)

        case duplicateChunk(Chunk.Kind)

        case invalidChunk(Chunk.Kind)

        case exceedsLimit
    }
}
