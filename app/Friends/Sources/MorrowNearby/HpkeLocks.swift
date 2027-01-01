// The locks of a connection, by CryptoKit's HPKE (RFC 9180): X25519, HKDF-SHA-256 and ChaCha20-Poly1305. Nothing in here is made up by us.
// Each phone uses one sender and one recipient, both in the mode in which the sender proves which key is its own. That key is in the signs both
// players have seen. So nobody else can put in a word, and nothing can be left out, changed or come in another order without being noticed.
#if canImport(CryptoKit)
import CryptoKit
import Foundation
import MorrowFriends

/// A class, so that what CryptoKit keeps in it is never copied about inside other values. Only the one `Meeting` it was made for ever has it.
public final class HpkeLocks: Locks, @unchecked Sendable {
    private static let suite = HPKE.Ciphersuite.Curve25519_SHA256_ChachaPoly
    private struct NotYet: Error {}

    /// Made for one connection, and gone with it. So what was said can't be opened later, by nobody.
    private let key = Curve25519.KeyAgreement.PrivateKey()
    private var theirs: Curve25519.KeyAgreement.PublicKey?, said: [UInt8] = []
    private var sender: HPKE.Sender?, recipient: HPKE.Recipient?
    public let publicKey: [UInt8]

    public init() { publicKey = [UInt8](key.publicKey.rawRepresentation) }

    public func meet(_ theirs: [UInt8], said: [UInt8]) throws -> [UInt8] {
        let other = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: Data(theirs))
        self.theirs = other
        self.said = said
        let sender = try HPKE.Sender(recipientKey: other, ciphersuite: Self.suite, info: Data(said), authenticatedBy: key)
        self.sender = sender
        return [UInt8](sender.encapsulatedKey)
    }
    public func open(with opens: [UInt8]) throws {
        guard let theirs else { throw NotYet() }
        recipient = try HPKE.Recipient(privateKey: key, ciphersuite: Self.suite, info: Data(said), encapsulatedKey: Data(opens), authenticatedBy: theirs)
    }
    public func lock(_ plain: [UInt8]) throws -> [UInt8] {
        guard sender != nil else { throw NotYet() }
        return [UInt8](try sender!.seal(Data(plain)))
    }
    public func unlock(_ locked: [UInt8]) throws -> [UInt8] {
        guard recipient != nil else { throw NotYet() }
        return [UInt8](try recipient!.open(Data(locked)))
    }
    public func secret() throws -> [UInt8] {
        guard let sender, let recipient else { throw NotYet() }
        let context = Data("beasts again".utf8)
        let both = try [sender.exportSecret(context: context, outputByteCount: 32), recipient.exportSecret(context: context, outputByteCount: 32)].map { $0.withUnsafeBytes { [UInt8]($0) } }
        // What one exports as the sender the other exports as the recipient, so they only differ in the order.
        return Sha256.digest(both[0].lexicographicallyPrecedes(both[1]) ? both[0] + both[1] : both[1] + both[0])
    }
}
#endif
