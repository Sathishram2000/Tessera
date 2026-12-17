import Foundation
import CryptoKit
import Security
import AppKit

// MARK: - Models

struct Note: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var body = ""
    var updated = Date()
}

struct Card: Codable, Identifiable, Equatable {
    var id = UUID()
    var nickname = ""
    var holder = ""
    var number = ""
    var expiry = ""
    var cvv = ""
    var style = 0

    var digits: String { number.filter(\.isNumber) }
    var last4: String { String(digits.suffix(4)) }
    var brand: String {
        switch digits.first {
        case "4": return "VISA"
        case "5", "2": return "mastercard"
        case "3": return "AMEX"
        case "6": return "RuPay"
        default: return "CARD"
        }
    }
    var grouped: String {
        stride(from: 0, to: digits.count, by: 4).map {
            let s = digits.index(digits.startIndex, offsetBy: $0)
            return String(digits[s..<(digits.index(s, offsetBy: 4, limitedBy: digits.endIndex) ?? digits.endIndex)])
        }.joined(separator: " ")
    }
}

struct Login: Codable, Identifiable, Equatable {
    var id = UUID()
    var site = ""
    var username = ""
    var password = ""
    var updated = Date()
}

struct OTPAccount: Codable, Identifiable, Equatable {
    var id = UUID()
    var issuer = ""
    var account = ""
    var secret = ""
    var digits = 6
    var period = 30
}

struct Vault: Codable {
    var notes: [Note] = []
    var cards: [Card] = []
    var logins: [Login] = []
    var otps: [OTPAccount] = []
}

// MARK: - Encryption (AES-GCM, key kept in the login Keychain)

enum VaultError: Error { case keychain(OSStatus), corrupt }

enum VaultCrypto {
    static let service = "app.tessera.vault"

    static func keychainKey(create: Bool) throws -> SymmetricKey {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "vault-key",
            kSecReturnData as String: true,
        ]
        var out: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &out)
        if status == errSecSuccess, let data = out as? Data { return SymmetricKey(data: data) }
        guard status == errSecItemNotFound, create else { throw VaultError.keychain(status) }

        let key = SymmetricKey(size: .bits256)
        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "vault-key",
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked,
            kSecValueData as String: key.withUnsafeBytes { Data($0) },
        ]
        let added = SecItemAdd(add as CFDictionary, nil)
        guard added == errSecSuccess else { throw VaultError.keychain(added) }
        return key
    }

    static func seal(_ data: Data, key: SymmetricKey) throws -> Data {
        guard let combined = try AES.GCM.seal(data, using: key).combined else { throw VaultError.corrupt }
        return combined
    }

    static func open(_ data: Data, key: SymmetricKey) throws -> Data {
        try AES.GCM.open(AES.GCM.SealedBox(combined: data), using: key)
    }
}

// MARK: - Store

final class Store: ObservableObject {
    @Published var vault = Vault() { didSet { if loaded { save() } } }
    @Published var loadError: String?
    @Published var toast: String?
    @Published var unlocked = false

    private var loaded = false
    private var key: SymmetricKey?
    let url: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Tessera", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("vault.bin")
    }

    private var started = false

    /// Shows a vault without touching the disk or Keychain: `loaded` stays false, so nothing is ever saved.
    func showDemo(_ v: Vault) {
        started = true
        vault = v
        unlocked = true
    }

    /// Called once Touch ID / the password has let you in, so the Keychain is never touched before that.
    /// Unlocking can wait on a Keychain permission prompt, so it runs off the main thread;
    /// the window shows an "Unlocking" screen until `unlocked` flips.
    func load() {
        guard !started else { return }
        started = true
        guard FileManager.default.fileExists(atPath: url.path) else { loaded = true; unlocked = true; return }
        let url = url
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { () throws -> (Vault, SymmetricKey) in
                let k = try VaultCrypto.keychainKey(create: false)
                let plain = try VaultCrypto.open(Data(contentsOf: url), key: k)
                return (try JSONDecoder().decode(Vault.self, from: plain), k)
            }
            DispatchQueue.main.async {
                switch result {
                case .success(let (v, k)):
                    self.vault = v // `loaded` is still false here, so this doesn't re-save
                    self.key = k
                    self.loaded = true
                case .failure(let error):
                    // `loaded` stays false so nothing ever overwrites the file we couldn't read.
                    self.loadError = "Couldn't unlock your vault (\(error)). The data file was left untouched at \(url.path)."
                }
                self.unlocked = true
            }
        }
    }

    private func save() {
        do {
            if key == nil { key = try VaultCrypto.keychainKey(create: true) }
            let data = try JSONEncoder().encode(vault)
            try VaultCrypto.seal(data, key: key!).write(to: url, options: .atomic)
        } catch {
            flash("Save failed: \(error)")
        }
    }

    func upsert<T: Identifiable>(_ item: T, in path: WritableKeyPath<Vault, [T]>) {
        if let i = vault[keyPath: path].firstIndex(where: { $0.id == item.id }) {
            vault[keyPath: path][i] = item
        } else {
            vault[keyPath: path].insert(item, at: 0)
        }
    }

    func delete<T: Identifiable>(_ item: T, in path: WritableKeyPath<Vault, [T]>) {
        vault[keyPath: path].removeAll { $0.id == item.id }
    }

    func flash(_ message: String) {
        toast = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            if self?.toast == message { self?.toast = nil }
        }
    }

    /// Sensitive values are wiped from the clipboard after 30s unless something else was copied since.
    func copy(_ text: String, label: String, sensitive: Bool = true) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        let stamp = pb.changeCount
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        flash(sensitive ? "\(label) copied · clears in 30s" : "\(label) copied")
        guard sensitive else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
            if NSPasteboard.general.changeCount == stamp { NSPasteboard.general.clearContents() }
        }
    }
}

// MARK: - TOTP (RFC 6238)

enum TOTP {
    static func base32(_ s: String) -> Data? {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        var bits = 0, value = 0
        var out = Data()
        for ch in s.uppercased() where !"= -".contains(ch) {
            guard let idx = alphabet.firstIndex(of: ch) else { return nil }
            value = (value << 5) | idx
            bits += 5
            if bits >= 8 {
                out.append(UInt8((value >> (bits - 8)) & 0xFF))
                bits -= 8
                value &= (1 << bits) - 1
            }
        }
        return out.isEmpty ? nil : out
    }

    static func code(secret: String, date: Date = .now, digits: Int = 6, period: Int = 30) -> String? {
        guard let key = base32(secret), period > 0 else { return nil }
        var counter = (UInt64(date.timeIntervalSince1970) / UInt64(period)).bigEndian
        let msg = withUnsafeBytes(of: &counter) { Data($0) }
        let mac = Array(HMAC<Insecure.SHA1>.authenticationCode(for: msg, using: SymmetricKey(data: key)))
        let off = Int(mac[mac.count - 1] & 0x0F)
        let bin = (UInt32(mac[off]) & 0x7F) << 24 | UInt32(mac[off + 1]) << 16
            | UInt32(mac[off + 2]) << 8 | UInt32(mac[off + 3])
        var mod: UInt32 = 1
        for _ in 0..<digits { mod *= 10 }
        return String(format: "%0\(digits)u", bin % mod)
    }

    /// Parses `otpauth://totp/Issuer:account?secret=...&issuer=...`
    static func parse(_ uri: String) -> OTPAccount? {
        guard let c = URLComponents(string: uri.trimmingCharacters(in: .whitespacesAndNewlines)),
              c.scheme == "otpauth", c.host == "totp" else { return nil }
        let q = Dictionary((c.queryItems ?? []).map { ($0.name.lowercased(), $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
        guard let secret = q["secret"], base32(secret) != nil else { return nil }
        let label = String(c.path.dropFirst())
        let parts = label.split(separator: ":", maxSplits: 1).map(String.init)
        var acc = OTPAccount()
        acc.secret = secret
        acc.issuer = q["issuer"] ?? (parts.count > 1 ? parts[0] : "")
        acc.account = parts.last ?? ""
        acc.digits = Int(q["digits"] ?? "") ?? 6
        acc.period = Int(q["period"] ?? "") ?? 30
        return acc
    }
}

// MARK: - Password helpers

enum Strength {
    /// 0...4
    static func score(_ p: String) -> Int {
        var s = 0
        if p.count >= 12 { s += 1 }
        if p.count >= 16 { s += 1 }
        if p.rangeOfCharacter(from: .uppercaseLetters) != nil && p.rangeOfCharacter(from: .lowercaseLetters) != nil { s += 1 }
        if p.rangeOfCharacter(from: .decimalDigits) != nil { s += 1 }
        if p.rangeOfCharacter(from: CharacterSet.alphanumerics.inverted) != nil { s += 1 }
        return min(s, 4)
    }

    static func isWeak(_ p: String) -> Bool { score(p) < 3 }

    static func generate(length: Int = 20) -> String {
        let chars = Array("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%^&*-_=+?")
        return String((0..<length).map { _ in chars.randomElement()! }) // SystemRandomNumberGenerator = CSPRNG
    }
}

// MARK: - Self-check (`Tessera --selftest`)

enum SelfTest {
    static func run() {
        let rfc = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ" // "12345678901234567890"
        precondition(TOTP.code(secret: rfc, date: Date(timeIntervalSince1970: 59), digits: 8) == "94287082")
        precondition(TOTP.code(secret: rfc, date: Date(timeIntervalSince1970: 1111111109), digits: 8) == "07081804")
        precondition(TOTP.code(secret: "not base32!") == nil)

        let a = TOTP.parse("otpauth://totp/GitHub:me%40mail.com?secret=JBSWY3DPEHPK3PXP&issuer=GitHub")
        precondition(a?.issuer == "GitHub" && a?.account == "me@mail.com" && a?.secret == "JBSWY3DPEHPK3PXP")
        precondition(TOTP.parse("https://example.com") == nil)

        precondition(Strength.isWeak("password"))
        precondition(!Strength.isWeak("Tr0ub4dor&3-horse-staple"))

        let key = SymmetricKey(size: .bits256)
        let msg = Data("hello vault".utf8)
        precondition(try! VaultCrypto.open(VaultCrypto.seal(msg, key: key), key: key) == msg)

        var c = Card(); c.number = "4242 4242 4242 4242"
        precondition(c.brand == "VISA" && c.last4 == "4242" && c.grouped == "4242 4242 4242 4242")
        precondition(Strength.crackTime("abc") == "Instantly")
        precondition(Strength.crackTime("Xk9#mP2$vL8q!Rt4zQ") == "Millennia+")
        var sv = Vault(); sv.notes = [Note(title: "Sync ✓", body: String(repeating: "long note ", count: 300))]
        sv.otps = [OTPAccount(issuer: "GitHub", secret: "JBSWY3DPEHPK3PXP")]
        let frames = try! Sync.frames(for: sv, code: "abcd-2345")
        precondition(frames.count >= 1 && frames.allSatisfy { $0.hasPrefix("TSR1:") })
        let back = try! Sync.vault(from: frames.reversed(), code: "ABCD2345")
        precondition(back.notes.first?.title == "Sync ✓" && back.otps.first?.secret == "JBSWY3DPEHPK3PXP")
        precondition((try? Sync.vault(from: frames, code: "WRONG234")) == nil)
        precondition(Sync.newCode().count == 8)
        precondition(Calc.afterEquals("1+1=", at: 3) == "1+1= 2")
        precondition(Calc.afterEquals("rent: 1,200 + 300*2=\nnext", at: 19) == "rent: 1,200 + 300*2= 1800\nnext")
        precondition(Calc.afterEquals("(2+3)×4 - 10% =", at: 14) == "(2+3)×4 - 10% = 19.9")
        precondition(Calc.afterEquals("7/2=", at: 3) == "7/2= 3.5")
        precondition(Calc.afterEquals("a = b", at: 2) == nil && Calc.afterEquals("42=", at: 2) == nil && Calc.afterEquals("1/0=", at: 3) == nil)
        precondition(Calc.afterEquals("1+1=x", at: 3) == nil)
        print("selftest: all checks passed")
    }
}

extension Vault {
    /// Logins whose password is shared with another login.
    var reusedIDs: Set<UUID> {
        Set(Dictionary(grouping: logins, by: \.password).values.filter { $0.count > 1 }.flatMap { $0.map(\.id) })
    }
}

extension Strength {
    /// Brute-force estimate at 100 billion guesses/sec. Only meaningful for non-dictionary passwords.
    static func crackTime(_ p: String) -> String {
        var pool = 0
        if p.rangeOfCharacter(from: .lowercaseLetters) != nil { pool += 26 }
        if p.rangeOfCharacter(from: .uppercaseLetters) != nil { pool += 26 }
        if p.rangeOfCharacter(from: .decimalDigits) != nil { pool += 10 }
        if p.rangeOfCharacter(from: CharacterSet.alphanumerics.inverted) != nil { pool += 33 }
        let secs = pow(2, Double(p.count) * log2(Double(max(pool, 2)))) / 1e11 / 2
        if secs < 1 { return "Instantly" }
        let units: [(Double, String, String)] = [(1, "second", "seconds"), (60, "minute", "minutes"), (3600, "hour", "hours"),
                                                 (86400, "day", "days"), (31_557_600, "year", "years"), (3_155_760_000, "century", "centuries")]
        if secs > 3_155_760_000 * 100 { return "Millennia+" }
        let (unit, one, many) = units.last { secs >= $0.0 }!
        let n = Int(secs / unit)
        return "\(n) \(n == 1 ? one : many)"
    }
}
