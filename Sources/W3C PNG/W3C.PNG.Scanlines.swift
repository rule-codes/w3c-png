internal import Byte
import W3C

extension W3C.PNG {

    struct Scanlines {

        private let header: Header

        private let passes: [(number: Int, grid: Adam7, width: Int, height: Int)]

        private(set) var picture: [Byte] = []

        private var index = 0

        private var row = 0

        private var filter: Filter?

        private var line: [Byte] = []

        private var previous: [Byte] = []

        init(_ header: Header) {
            self.header = header
            let grids =
                switch header.interlacing {
                case .none: [Adam7(xStart: 0, yStart: 0, xStep: 1, yStep: 1)]
                case .adam7: Adam7.passes
                }
            passes = grids.enumerated().compactMap { offset, grid in
                grid.extent(width: header.width, height: header.height).map { (offset + 1, grid, $0.width, $0.height) }
            }
        }
    }
}

extension W3C.PNG.Scanlines {

    var isComplete: Bool {
        index == passes.count
    }

    private var bitsPerPixel: Int {
        header.colorType.channels * header.bitDepth
    }

    private func byteCount(_ width: Int) -> Int {
        (width * bitsPerPixel + 7) / 8
    }

    mutating func read(
        _ data: [Byte],
        _ receive: (W3C.PNG.Decoder.Event) -> Void
    ) throws(W3C.PNG.ParseError) {
        var rest = data[...]
        while !rest.isEmpty, !isComplete {
            guard let filter else {
                self.filter = try W3C.PNG.Filter(rest.removeFirst())
                continue
            }
            let count = byteCount(passes[index].width)
            let piece = rest.prefix(count - line.count)
            line.append(contentsOf: piece)
            rest = rest[piece.endIndex...]
            guard line.count == count else { return }
            reverse(filter)
            give(receive)
            self.filter = nil
        }
    }

    private mutating func reverse(_ filter: W3C.PNG.Filter) {
        guard filter != .none else { return }
        let bytesPerPixel = (bitsPerPixel + 7) / 8
        let isFirst = previous.isEmpty
        for i in line.indices {
            let hasLeft = i >= bytesPerPixel
            let prediction = filter.prediction(
                left: hasLeft ? line[i - bytesPerPixel].underlying : 0,
                above: isFirst ? 0 : previous[i].underlying,
                aboveLeft: hasLeft && !isFirst ? previous[i - bytesPerPixel].underlying : 0
            )
            line[i] = Byte(line[i].underlying &+ prediction)
        }
    }

    private mutating func give(_ receive: (W3C.PNG.Decoder.Event) -> Void) {
        let (number, grid, width, height) = passes[index]
        let y = grid.yStart + row * grid.yStep
        let isInterlaced = header.interlacing == .adam7
        if isInterlaced { place(grid, width: width, at: y) }
        receive(
            .row(
                W3C.PNG.Row(
                    y: y,
                    x: grid.xStart,
                    step: grid.xStep,
                    width: width,
                    pass: isInterlaced ? number : nil,
                    bytes: line
                )
            )
        )
        swap(&line, &previous)
        line.removeAll(keepingCapacity: true)
        row += 1
        guard row == height else { return }
        row = 0
        index += 1
        previous.removeAll(keepingCapacity: true)
        guard isInterlaced else { return }
        extend(to: header.height * byteCount(header.width))
        receive(.pass(W3C.PNG.Pass(number: number, pixels: picture)))
    }

    private mutating func place(_ grid: W3C.PNG.Adam7, width: Int, at y: Int) {
        let scanline = byteCount(header.width)
        extend(to: (y + 1) * scanline)
        for x in 0..<width {
            W3C.PNG.Adam7.copy(
                from: line,
                at: 0,
                index: x,
                to: &picture,
                at: y * scanline,
                index: grid.xStart + x * grid.xStep,
                bitsPerPixel: bitsPerPixel
            )
        }
    }

    private mutating func extend(to count: Int) {
        guard picture.count < count else { return }
        picture.append(contentsOf: repeatElement(Byte(0), count: count - picture.count))
    }
}
