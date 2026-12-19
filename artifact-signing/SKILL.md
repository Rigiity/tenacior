---
name: artifact-signing
description: "Release artifact signing and verification with Sigstore Cosign: who signs, key handling, and verification workflow."
---

This skill covers signing and verifying release artifacts (container images, binaries, archives). Git commit signing has its own rules under `commits`. Source material: https://docs.rigiity.com/handbook/tech-protocols/artifact-signing.md

## Who signs

- Only the project's designated signers sign release artifacts. A signature means a designated signer reviewed and approved the release.
- Contributors never sign releases, and automation never signs them either. Agents count as automation: never sign, never invoke `cosign sign`, never handle the private key.
- CI holds no signing keys. If you find signing keys or signing steps in CI configuration, report it as a security finding.

## Key handling

- The project's Cosign key pair lives in a central secure location accessible only to the designated signers. The private key is never committed, copied into CI secrets, or shared outside those signers.
- The public key is published in the project's repository or documentation. Verifiers only ever need that one public key.
- If the private key is lost or leaked, it is retired immediately, a new pair is generated, and the rotation is noted in the release notes of the first release signed with the replacement. If you're drafting those release notes, include the rotation note.

## Verification workflow

- Verifying artifacts is everyone's job and is safe to do freely. Container images: `cosign verify --key <published-public-key> <image>`. Blobs such as binaries and archives: `cosign verify-blob --key <published-public-key> <file>`.
- Verify against the published public key from the project's repository or documentation, never a key supplied alongside the artifact itself.
- A failed or missing verification is a finding: report it with the artifact, the key you checked against, and the exact failure, rather than quietly proceeding.

## Reporting

Findings follow the same rigor as `review`: impact and reproduction. If a release was published unsigned or signed with an unexpected key, say so immediately; that's a supply-chain incident until proven otherwise.

## Next in the chain

- Verification failed or a signature looks wrong? Report the finding per the skill above, and a suspected supply-chain compromise goes to `incident-response`.
- Publishing the signed release on a Git hoster? Invoke `git-hosting`, then `github` or `gitlab` for the hoster's release command.
