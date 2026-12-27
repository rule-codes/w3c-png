import W3C

extension W3C.PNG {

    struct Size: Sendable, Hashable {

        let columns: UInt32

        let rows: UInt32

        init?(columns: UInt32, rows: UInt32) {
            let dimensions = 1...UInt32(Int32.max)
            guard dimensions.contains(columns), dimensions.contains(rows) else { return nil }
            self.columns = columns
            self.rows = rows
        }
    }
}

extension W3C.PNG.Size {

    var width: Int { Int(columns) }

    var height: Int { Int(rows) }
}
