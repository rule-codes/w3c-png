#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Cardinal
    import Testing
    import W3C_PNG

    extension Allocations {
        @Test
        func `PNG image, serialize and parse`() throws {
            let pixels = [Byte](repeating: Byte(bitPattern: 0x40), count: 12)
            let palette = [W3C.PNG.PaletteEntry(r: Byte(bitPattern: 1), g: Byte(bitPattern: 2), b: Byte(bitPattern: 3))]
            let image = try W3C.PNG.Image(width: 2, height: 2, colorType: .rgb, bitDepth: 8, rawPixels: pixels)
            let bytes = W3C.PNG.serialize(image)
            let keyword = try #require(W3C.PNG.Keyword("Title"))
            var metadata = W3C.PNG.Metadata()
            metadata.background = .rgb(red: 1, green: 2, blue: 3)
            let chunks = try W3C.PNG.chunks(bytes)
            let entries = [W3C.PNG.SuggestedPalette.Entry(red: 1, green: 2, blue: 3, alpha: 4, frequency: 5)]
            var output: [Byte] = []
            output.reserveCapacity(4096)
            Self.record("W3C.PNG.PaletteEntry.init(r:g:b:)", expected: 0) {
                Benchmark.consume(W3C.PNG.PaletteEntry(r: Byte(bitPattern: 1), g: Byte(bitPattern: 2), b: Byte(bitPattern: 3)))
            }
            Self.record("W3C.PNG.Image.init(width:height:colorType:bitDepth:rawPixels:palette:cicp:sRGB:gamma:metadata:)", expected: 0) {
                do {
                    Benchmark.consume(
                        try W3C.PNG.Image(
                            width: 2,
                            height: 2,
                            colorType: .rgb,
                            bitDepth: 8,
                            rawPixels: pixels,
                            palette: palette,
                            cicp: .sRGB,
                            sRGB: .perceptual,
                            gamma: .sRGB,
                            metadata: metadata
                        )
                    )
                } catch {}
            }
            Self.record("W3C.PNG.Image.scanlineByteCount", expected: 0) { Benchmark.consume(image.scanlineByteCount) }
            Self.record("W3C.PNG.serialize(_:filter:level:interlacing:)", expected: 17) { Benchmark.consume(W3C.PNG.serialize(image)) }
            Self.record("W3C.PNG.serialize(_:into:filter:level:interlacing:)", expected: 14) {
                output.removeAll(keepingCapacity: true)
                W3C.PNG.serialize(image, into: &output)
                Benchmark.consume(output)
            }
            Self.record("W3C.PNG.serialize(chunks:into:)", expected: 3) {
                output.removeAll(keepingCapacity: true)
                W3C.PNG.serialize(chunks: chunks, into: &output)
                Benchmark.consume(output)
            }
            Self.record("W3C.PNG.chunks(_:)", expected: 5) {
                do { Benchmark.consume(try W3C.PNG.chunks(bytes)) } catch {}
            }
            Self.record("W3C.PNG.ICCProfile.init(name:bytes:)", expected: 0) {
                Benchmark.consume(W3C.PNG.ICCProfile(name: keyword, bytes: pixels))
            }
            Self.record("W3C.PNG.SuggestedPalette.init(name:depth:entries:)", expected: 0) {
                Benchmark.consume(W3C.PNG.SuggestedPalette(name: keyword, depth: .eight, entries: entries))
            }
            Self.record("W3C.PNG.Text.init(keyword:string:form:compression:)", expected: 0) {
                Benchmark.consume(W3C.PNG.Text(keyword: keyword, string: "text", form: .latin))
            }
            Self.record("W3C.PNG.Header.init(parsing:)", expected: 0) {
                do { Benchmark.consume(try W3C.PNG.Header(parsing: bytes)) } catch {}
            }
            Self.record("W3C.PNG.parse(_:)", expected: 10) {
                do { Benchmark.consume(try W3C.PNG.parse(bytes)) } catch {}
            }
        }
    }
#endif
