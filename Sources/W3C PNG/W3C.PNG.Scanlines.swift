internal import Byte
import W3C

extension W3C.PNG {

    struct Scanlines {

        private let layout: Layout

        private let isInterlaced: Bool

        private var passes: ArraySlice<(number: Int, grid: Adam7, size: Size)>

        private(set) var picture: [Byte] = []

        private var row = 0

        private var filter: Filter?

        private var line: [Byte] = []

        private var previous: [Byte] = []

        init(_ header: Header) {
            layout = header.layout
            isInterlaced = header.interlacing == .adam7
            let size = layout.size
            passes = ArraySlice(
                zip(1..., isInterlaced ? Adam7.passes : [.whole]).compactMap { number, grid in
                    grid.size(of: size).map { (number, grid, $0) }
                }
            )
        }
    }
}

extension W3C.PNG.Scanlines {

    var isComplete: Bool {
        passes.isEmpty
    }

    mutating func read(
        _ data: [Byte],
        _ receive: (W3C.PNG.Decoder.Event) -> Void
    ) throws(W3C.PNG.ParseError) {
        var rest = data[...]
        while !rest.isEmpty, let (number, grid, size) = passes.first {
            guard let filter else {
                self.filter = try W3C.PNG.Filter(rest.removeFirst())
                continue
            }
            let count = layout.scanlineByteCount(size)
            let piece = rest.prefix(max(count - line.count, 0))
            line.append(contentsOf: piece)
            rest = rest.dropFirst(piece.count)
            guard line.count == count else { return }
            reverse(filter)
            give(number, grid, size, receive)
            self.filter = nil
        }
    }

    private mutating func reverse(_ filter: W3C.PNG.Filter) {
        guard filter != .none else { return }
        let bytesPerPixel = layout.bytesPerPixel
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

    private mutating func give(
        _ number: Int,
        _ grid: W3C.PNG.Adam7,
        _ size: W3C.PNG.Size,
        _ receive: (W3C.PNG.Decoder.Event) -> Void
    ) {
        let y = grid.row(row)
        if isInterlaced { place(grid, width: size.width, at: y) }
        receive(
            .row(
                W3C.PNG.Row(
                    y: y,
                    x: Int(grid.xStart),
                    step: grid.xStep,
                    width: size.width,
                    pass: isInterlaced ? number : nil,
                    bytes: line
                )
            )
        )
        swap(&line, &previous)
        line.removeAll(keepingCapacity: true)
        row += 1
        guard row == size.height else { return }
        row = 0
        passes = passes.dropFirst()
        previous.removeAll(keepingCapacity: true)
        guard isInterlaced else { return }
        extend(toRow: layout.size.height)
        receive(.pass(W3C.PNG.Pass(number: number, pixels: picture)))
    }

    private mutating func place(_ grid: W3C.PNG.Adam7, width: Int, at y: Int) {
        extend(toRow: y &+ 1)
        let start = y &* layout.scanlineByteCount
        let bitsPerPixel = layout.bitsPerPixel
        for x in 0..<width {
            W3C.PNG.Adam7.copy(
                from: line,
                at: 0,
                index: x,
                to: &picture,
                at: start,
                index: grid.column(x),
                bitsPerPixel: bitsPerPixel
            )
        }
    }

    private mutating func extend(toRow end: Int) {
        let count = end &* layout.scanlineByteCount
        picture.append(contentsOf: repeatElement(Byte(0), count: max(count &- picture.count, 0)))
    }
}
