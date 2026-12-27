import W3C

extension W3C.PNG {

    struct Budget {

        private(set) var remaining: UInt

        private(set) var isExceeded = false

        init(_ size: UInt) {
            remaining = size
        }
    }
}

extension W3C.PNG.Budget {

    mutating func spend(_ count: Int) -> Bool {
        let (left, isOver) = remaining.subtractingReportingOverflow(UInt(bitPattern: count))
        guard !isOver else {
            isExceeded = true
            return false
        }
        remaining = left
        return true
    }

    mutating func spend(compressing count: Int) -> Bool {
        spend(count) && spend(count / 512 + 1024)
    }
}
