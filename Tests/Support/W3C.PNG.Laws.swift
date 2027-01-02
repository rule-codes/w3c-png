public import W3C
public import W3C_PNG

extension W3C.PNG {
    public enum Laws {}
}

extension W3C.PNG.Laws {
    @inlinable
    public static func depth<S: W3C.PNG.Sample>(_: S.Type) -> Bool {
        S.bitWidth == 8 || S.bitWidth == 16
    }
}
