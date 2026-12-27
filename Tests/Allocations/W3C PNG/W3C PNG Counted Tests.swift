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
            var decoded = W3C.PNG.Decoder()
            try decoded.update(bytes) { _ in }
            let row = [Byte](repeating: Byte(bitPattern: 0x40), count: 6)
            var encoder = try W3C.PNG.Encoder(width: 2, height: 2, colorType: .rgb, bitDepth: 8)
            try encoder.update(row, into: &output)
            var finished = encoder
            try finished.update(row, into: &output)
            Self.record("W3C.PNG.Image.rgba(of:)", expected: 1) {
                do { Benchmark.consume(try image.rgba(of: UInt8.self)) } catch {}
            }
            Self.record("W3C.PNG.Image.grayscaleAlpha(of:)", expected: 1) {
                do { Benchmark.consume(try image.grayscaleAlpha(of: UInt8.self)) } catch {}
            }
            let header = try W3C.PNG.Header(parsing: bytes)
            Self.record("W3C.PNG.Header.width", expected: 0) { Benchmark.consume(header.width) }
            Self.record("W3C.PNG.Header.height", expected: 0) { Benchmark.consume(header.height) }
            Self.record("W3C.PNG.Header.bitDepth", expected: 0) { Benchmark.consume(header.bitDepth) }
            Self.record("W3C.PNG.Header.colorType", expected: 0) { Benchmark.consume(header.colorType) }
            let chunk = try #require(chunks.first)
            Self.record("W3C.PNG.Metadata.Unrecognized.init(chunk:position:)", expected: 0) {
                Benchmark.consume(W3C.PNG.Metadata.Unrecognized(chunk: chunk, position: .beforeData))
            }
            var passes: [W3C.PNG.Pass] = []
            var interlaced = W3C.PNG.Decoder()
            try interlaced.update(W3C.PNG.serialize(image, interlacing: .adam7)) { event in
                if case .pass(let pass) = event { passes.append(pass) }
            }
            let pass = try #require(passes.first)
            Self.record("W3C.PNG.Pass.columnStride", expected: 0) { Benchmark.consume(pass.columnStride) }
            Self.record("W3C.PNG.Pass.rowStride", expected: 0) { Benchmark.consume(pass.rowStride) }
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
            Self.record("W3C.PNG.serialize(_:filter:level:interlacing:)", expected: 24) { Benchmark.consume(W3C.PNG.serialize(image)) }
            Self.record("W3C.PNG.serialize(_:into:filter:level:interlacing:)", expected: 21) {
                output.removeAll(keepingCapacity: true)
                W3C.PNG.serialize(image, into: &output)
                Benchmark.consume(output)
            }
            Self.record("W3C.PNG.serialize(chunks:into:)", expected: 3) {
                output.removeAll(keepingCapacity: true)
                W3C.PNG.serialize(chunks: chunks, into: &output)
                Benchmark.consume(output)
            }
            Self.record("W3C.PNG.chunks(_:)", expected: 6) {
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
            Self.record("W3C.PNG.parse(_:limit:)", expected: 10) {
                do { Benchmark.consume(try W3C.PNG.parse(bytes)) } catch {}
            }
            Self.record("W3C.PNG.Limit.init(width:height:size:)", expected: 0) {
                Benchmark.consume(W3C.PNG.Limit(width: 100, height: 100, size: 100))
            }
            Self.record("W3C.PNG.Decoder.init(limit:)", expected: 0) { Benchmark.consume(W3C.PNG.Decoder()) }
            Self.record("W3C.PNG.Decoder.update(_:_:)", expected: 9) {
                var decoder = W3C.PNG.Decoder()
                do { try decoder.update(bytes) { Benchmark.consume($0) } } catch {}
            }
            Self.record("W3C.PNG.Decoder.finish()", expected: 0) {
                do { try decoded.finish() } catch {}
            }
            Self.record("W3C.PNG.Encoder.init(width:height:colorType:bitDepth:palette:cicp:sRGB:gamma:metadata:filter:level:interlacing:)", expected: 1) {
                do { Benchmark.consume(try W3C.PNG.Encoder(width: 2, height: 2, colorType: .rgb, bitDepth: 8)) } catch {}
            }
            Self.record("W3C.PNG.Encoder.update(_:into:)", expected: 4) {
                var copy = encoder
                output.removeAll(keepingCapacity: true)
                do { try copy.update(row, into: &output) } catch {}
            }
            Self.record("W3C.PNG.Encoder.finish(into:)", expected: 12) {
                output.removeAll(keepingCapacity: true)
                do { try finished.finish(into: &output) } catch {}
            }
        }
    }
#endif
