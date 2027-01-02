import Testing
import W3C
import W3C_PNG
import W3C_PNG_Test_Support

@Suite struct `W3C.PNG.Laws Tests` {
    @Test func `the samples are as wide as PNG gives them`() {
        #expect(W3C.PNG.Laws.depth(UInt8.self))
        #expect(W3C.PNG.Laws.depth(UInt16.self))
    }
}
