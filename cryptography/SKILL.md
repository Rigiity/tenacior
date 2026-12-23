---
name: cryptography
description: "Use cryptography correctly and experiment safely: encoding versus encryption, symmetric, asymmetric, key exchange, hashing, randomness, testing, and custom-crypto safeguards."
---

Cryptography fails silently: a wrong mode, reused nonce, fast password hash, or missing authentication looks like it works. Use this skill when choosing, using, testing, or experimenting with cryptography. The production and experimental policy for custom crypto lives in `security`'s Custom cryptography section; this skill covers the craft. Source material: https://docs.rigiity.com/handbook/tech-protocols/security-guidelines.md (secret handling and signing); cryptography design guidance is independent.

## Policy boundary

- Custom primitives, modes, and protocols follow the same rules as `security`'s Custom cryptography policy. Production uses established primitives, standard modes, and vetted libraries; experiments are allowed when clearly marked experimental and unaudited and kept out of production and real data; real use needs professional cryptanalysis and battle-testing first.

## Start with vetted libraries

- Prefer high-level, misuse-resistant libraries and KMS/HSM services over assembling low-level primitives; do not invent primitives, modes, or protocols for production.
- Confirm current algorithm, parameter, and library recommendations with `research`; cryptographic guidance ages.
- Keep dependencies minimal and audited per `dependencies`.

## Know what each tool does

- Encoding and decoding (Base64, hex, URL encoding, serialization) are not encryption and provide no confidentiality or cryptographic integrity.
- Encryption, hashing, MACs, KDFs, signatures, and checksums solve different problems; do not substitute one for another.
- Use the threat model from `security` to choose the property needed: confidentiality, integrity, authenticity, password verification, or key agreement.

## Symmetric cryptography

- Use AEAD modes (for example AES-GCM, ChaCha20-Poly1305, or XChaCha20-Poly1305) so confidentiality and integrity travel together.
- Never reuse a nonce with the same key. Prefer random or extended nonces and the library's misuse-resistant API; in production, avoid custom modes and ECB.
- Authenticate associated data where headers or context must be bound to the ciphertext; keep keys secret and rotate them.
- Derive subkeys with a standard KDF (for example HKDF) instead of reusing one key across purposes.

## Asymmetric cryptography and key exchange

- Use established schemes for encryption, signatures, and key agreement (for example X25519/ECDH, Ed25519/ECDSA, RSA-OAEP/PSS) through vetted libraries.
- For encrypting data, use hybrid encryption: asymmetric crypto for key agreement or key wrapping, symmetric AEAD for the payload.
- Authenticate key exchange to prevent man-in-the-middle attacks; do not invent protocols, padding, or transcript constructions for production.
- Verify signatures against the expected key and context; keep crypto agility and track post-quantum migration and hybrid KEM guidance with `research`.

## Hashing, MACs, and passwords

- Use cryptographic hashes (SHA-2, SHA-3, BLAKE3) for integrity and content addressing, not for confidentiality.
- Use HMAC or an AEAD's authentication tag for keyed integrity; in production, do not build MACs from H(secret || message) because of length-extension attacks.
- Store passwords with a slow, salted, memory-hard password hash (Argon2id first; scrypt, bcrypt, or PBKDF2 where required) and tune cost to current guidance. Fast hashes like SHA-256 are not password storage.
- Use a unique salt per password and consider a pepper where the deployment supports it.

## Randomness, keys, and side channels

- Generate keys, nonces, salts, and tokens with the OS or library CSPRNG; never use predictable seeds, timestamps, or counters as secrets.
- Keep keys out of source, logs, errors, and telemetry; use a secret manager or KMS where available and define rotation and retirement.
- Use constant-time comparison and library primitives for secret-dependent work; avoid custom branching or table lookups on secrets. Best-effort zeroization is good hygiene, not a guarantee.

## Testing and verification

- Use known-answer test vectors from the relevant standard; add negative tests for tampered ciphertext, wrong keys, truncated inputs, and nonce reuse.
- Differential-test against a reference implementation where one exists; use property-based and fuzz tests (`fuzzing`) for parsers, encodings, and protocol state machines.
- Verify the exact library API and version with `research`; do not guess parameter names or defaults.
- Get independent review for anything beyond straightforward use of a vetted library.

## Experimental custom cryptography

- Write down the security goals, threat model, assumptions, and non-goals before coding; state which primitive, mode, or protocol is being explored.
- Compose or invent deliberately, keep the experiment isolated from production code and real data, and record what professional cryptanalysis would need to review.
- Keep known-answer vectors, differential results, and known limitations with the experiment; if it is headed toward real use, flag it and follow `security`'s review bar.

## Next in the chain

- Choosing or adding a crypto library? `dependencies` audits it; `research` confirms current guidance.
- Writing tests for crypto behavior? `writing-tests`, then `rotten-tests`, `mutation-checks`, and `fuzzing` for generated inputs.
- Auditing existing crypto misuse? `vulnerability-audit` and `security`.
- Signing or verifying release artifacts? `artifact-signing`.
