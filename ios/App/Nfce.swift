import Foundation

/// 브라질 영수증(NFC-e) QR 주소 확인과 세무서 페이지 가져오기
enum Nfce {
    /// 세무서(…gov.br) 주소만 허용
    static func url(_ raw: String) -> URL? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.lowercased().hasPrefix("http"),
              let u = URL(string: s) ?? s.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed).flatMap(URL.init(string:)),
              let h = u.host?.lowercased(), h.hasSuffix(".gov.br") else { return nil }
        return u
    }
    static func fetch(_ u: URL, done: @escaping (String?) -> Void) {
        var c = URLComponents(url: u, resolvingAgainstBaseURL: false)
        c?.scheme = "https"
        get(c?.url ?? u) { html in if html == nil, u.scheme?.lowercased() == "http" { get(u, done) } else { done(html) } }
    }
    private static func get(_ u: URL, _ done: @escaping (String?) -> Void) {
        var r = URLRequest(url: u, timeoutInterval: 20)
        r.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        r.setValue("pt-BR,pt;q=0.9", forHTTPHeaderField: "Accept-Language")
        URLSession(configuration: .ephemeral).dataTask(with: r) { data, resp, _ in
            var out: String?
            if let d = data, let h = resp as? HTTPURLResponse, h.statusCode < 400 { out = decode(d, h.textEncodingName) }
            DispatchQueue.main.async { done(out) }
        }.resume()
    }
    static func decode(_ d: Data, _ name: String?) -> String {
        var n = name
        if n == nil, let head = String(data: d.prefix(3000), encoding: .isoLatin1),
           let r = head.range(of: "charset=[\"']?[\\w-]+", options: [.regularExpression, .caseInsensitive]) {
            n = head[r].split(separator: "=").last.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\"'")) }
        }
        if let n {
            let cf = CFStringConvertIANACharSetNameToEncoding(n as CFString)
            if cf != kCFStringEncodingInvalidId, let s = String(data: d, encoding: .init(rawValue: CFStringConvertEncodingToNSStringEncoding(cf))) { return s }
        }
        return String(decoding: d, as: UTF8.self)
    }
}
