import Foundation
import CryptoKit

// 限定在该摄像头的本地 ONVIF 服务，禁止把认证信息重定向到其他设备。
private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum PTZError: String, Error {
    case login = "请在设置中检查设备账号和密码"
    case missing = "设备未提供云台配置"
    case rejected = "设备未接受云台指令"
    case offline = "无法连接云台服务"
}

private func escape(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
}

final class ONVIF {
    private let camera: Camera
    private let session: URLSession
    private var token = ""

    init(_ camera: Camera) {
        self.camera = camera
        let config = URLSessionConfiguration.ephemeral
        config.connectionProxyDictionary = [:]
        config.timeoutIntervalForResource = 3
        config.urlCredentialStorage = nil
        config.urlCache = nil
        session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    }

    deinit { session.invalidateAndCancel() }

    // 按 WS-Security UsernameToken 规范，每次请求生成独立的随机数与摘要。
    private func security() -> String {
        guard !camera.password.isEmpty else { return "" }
        let nonce = Data((0..<20).map { _ in UInt8.random(in: 0...255) })
        let time = ISO8601DateFormatter().string(from: Date())
        let input = nonce + Data(time.utf8) + Data(camera.password.utf8)
        let digest = Data(Insecure.SHA1.hash(data: input)).base64EncodedString()
        let base = "http://docs.oasis-open.org/wss/2004/01/oasis-200401-wss"
        return """
        <s:Header><wsse:Security s:mustUnderstand="1" xmlns:wsse="\(base)-wssecurity-secext-1.0.xsd" xmlns:wsu="\(base)-wssecurity-utility-1.0.xsd">
        <wsse:UsernameToken><wsse:Username>\(escape(camera.user))</wsse:Username>
        <wsse:Password Type="\(base)-username-token-profile-1.0#PasswordDigest">\(digest)</wsse:Password>
        <wsse:Nonce EncodingType="\(base)-soap-message-security-1.0#Base64Binary">\(nonce.base64EncodedString())</wsse:Nonce>
        <wsu:Created>\(time)</wsu:Created></wsse:UsernameToken></wsse:Security></s:Header>
        """
    }

    @discardableResult
    func request(_ verb: String, _ body: String = "") async throws -> XMLDocument {
        let service = verb == "GetProfiles" ? "ver10/media" : "ver20/ptz"
        let ns = "http://www.onvif.org/\(service)/wsdl"
        let url = URL(string: "http://\(camera.ip):2020/onvif/service")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/soap+xml; charset=utf-8; action=\"\(ns)/\(verb)\"", forHTTPHeaderField: "Content-Type")
        req.httpBody = Data("""
        <s:Envelope xmlns:s="http://www.w3.org/2003/05/soap-envelope" xmlns:t="\(ns)" xmlns:tt="http://www.onvif.org/ver10/schema">
        \(security())<s:Body><t:\(verb)>\(body)</t:\(verb)></s:Body></s:Envelope>
        """.utf8)
        let (data, response) = try await session.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode
        if code == 401 || code == 403 || data.range(of: Data("NotAuthorized".utf8)) != nil {
            throw PTZError.login
        }
        guard code == 200,
              let doc = try? XMLDocument(data: data, options: .nodeLoadExternalEntitiesNever),
              try !doc.nodes(forXPath: "//*[local-name()='\(verb)Response']").isEmpty else {
            throw PTZError.rejected
        }
        return doc
    }

    func prepare() async throws {
        let profiles = try await request("GetProfiles")
        let path = "//*[local-name()='Profiles'][*[local-name()='PTZConfiguration']]/@token"
        guard let value = try profiles.nodes(forXPath: path).first?.stringValue, !value.isEmpty else {
            throw PTZError.missing
        }
        token = "<t:ProfileToken>\(escape(value))</t:ProfileToken>"
    }

    func move(_ direction: CGPoint, speed: Int) async throws {
        let rate = CGFloat(speed) / 5
        let xy = "x=\"\(direction.x * rate)\" y=\"\(direction.y * rate)\""
        // 按住时续发，网络丢失时设备端仍有短超时保护。
        try await request("ContinuousMove", token + "<t:Velocity><tt:PanTilt \(xy)/></t:Velocity><t:Timeout>PT1S</t:Timeout>")
    }

    func stop() async throws {
        try await request("Stop", token + "<t:PanTilt>true</t:PanTilt><t:Zoom>false</t:Zoom>")
    }
}
