internal import Byte
internal import IETF_RFC_1950
import W3C

extension W3C.PNG {

    static func inflated(_ data: ArraySlice<Byte>) -> [Byte]? {
        do throws(IETF.RFC.`1950`.Error) {
            return try IETF.RFC.`1950`.decompress(data)
        } catch {
            return nil
        }
    }
}
