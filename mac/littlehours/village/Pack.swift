// The village's scenes on the disk. make_village.cs writes a .fine, all planes as they are; here it becomes a .village, two
// thirds as large, each channel packed by itself: then only what is needed just now has to be read (two of the sun's 32 times)
import Compression
import Foundation

struct Stream: Codable { let name: String; let wide: Int; let packed: Int }                                    // (wide: bytes for each pixel, 1 or 2; "ground" is as it is)
enum Pack {
    struct Plane: Decodable { let name: String; let bytes: Int; let packed: Int }
    struct Head: Decodable { let width: Int; let height: Int; let planes: [Plane] }
    static func squeeze(_ b: [UInt8]) -> Data { var o = [UInt8](repeating: 0, count: b.count + 65536); let n = compression_encode_buffer(&o, o.count, b, b.count, nil, COMPRESSION_LZFSE); return Data(o[0..<n]) }
    static func open(_ data: Data, _ at: Int, _ packed: Int, _ whole: Int, _ how: compression_algorithm = COMPRESSION_LZFSE) -> [UInt8]? { [UInt8](unsafeUninitializedCapacity: whole) { o, n in n = data.withUnsafeBytes { compression_decode_buffer(o.baseAddress!, whole, $0.baseAddress!.advanced(by: at).assumingMemoryBound(to: UInt8.self), packed, nil, how) } } }

    static func make(_ from: URL, _ to: URL) throws {
        let data = try Data(contentsOf: from, options: .mappedIfSafe), n = Int(data.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) }), json = data.subdata(in: 4..<4 + n), head = try JSONDecoder().decode(Head.self, from: json), count = head.width * head.height; var tells = try JSONSerialization.jsonObject(with: json) as! [String: Any], at = 4 + n, out: [(Stream, Data)] = []; let lock = NSLock()
        for p in head.planes {
            let ground = p.name == "ground", rest = tells["grid"] as! [String: Any], whole = ground ? (rest["across"] as! Int) * (rest["deep"] as! Int) * 4 : count * p.bytes; guard let b = open(data, at, p.packed, whole, COMPRESSION_ZLIB), b.count == whole else { throw CocoaError(.fileReadCorruptFile) }; at += p.packed; if ground { out.append((Stream(name: "ground", wide: 4, packed: 0), squeeze(b))); continue }
            // facing has 16 bits in each (10 are enough for which way it is), the others 8
            let channels = p.bytes == 8 ? 4 : p.bytes; var parts = [(Stream, Data)?](repeating: nil, count: channels); DispatchQueue.concurrentPerform(iterations: channels) { c in
                var o: [UInt8]; if p.bytes == 8 { o = [UInt8](repeating: 0, count: count * 2); b.withUnsafeBytes { let q = $0.bindMemory(to: UInt16.self); for k in 0..<count { let v = c < 3 ? min(1023, (Int(q[k * 4 + c]) + 32) >> 6) : Int(q[k * 4 + 3]); o[k] = UInt8(v >> 8); o[count + k] = UInt8(v & 255) } } } else { o = [UInt8](repeating: 0, count: count); for k in 0..<count { o[k] = b[k * p.bytes + c] }; if p.name.hasPrefix("colour") && c < 3 { for k in stride(from: count - 1, to: 0, by: -1) { o[k] = o[k] &- o[k - 1] } } }                   // (the colours: how they differ from the one before)
                let s = squeeze(o), name = p.name.hasPrefix("sun") ? "sun\(Int(p.name.dropFirst(3))! * 4 + c)" : "\(p.name).\(c)"; lock.lock(); parts[c] = (Stream(name: name, wide: p.bytes == 8 ? 2 : 1, packed: 0), s); lock.unlock() }
            out += parts.map { $0! }
        }
        tells["planes"] = nil; tells["streams"] = out.map { ["name": $0.0.name, "wide": $0.0.wide, "packed": $0.1.count] as [String: Any] }; let told = try JSONSerialization.data(withJSONObject: tells); var file = Data(); withUnsafeBytes(of: Int32(told.count)) { file.append(contentsOf: $0) }; file.append(told); for (_, d) in out { file.append(d) }; try file.write(to: to, options: .atomic); print("\(to.lastPathComponent): \(data.count / 1_000_000) MB is \(file.count / 1_000_000)")
    }
}
