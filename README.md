# sq — the Sequoia-PGP command line tool

`sq` is the command line frontend for [Sequoia-PGP](https://sequoia-pgp.org/), an
OpenPGP implementation written in Rust. It covers everyday OpenPGP work:
generating and managing keys (including post-quantum cipher suites),
encrypting, decrypting, signing, verifying, discovering certificates on the
network, and managing trust with a built-in Web of Trust.

> This document is an unofficial usage guide. Option names can change between
> releases, so confirm any command with `sq <subcommand> --help` before relying
> on it in scripts. See [Fingerprints](#fingerprints) for what each fingerprint
> placeholder means.

## Fingerprints

Every fingerprint in this guide is the **primary key fingerprint** of a
certificate, written `<PRIMARY_FPR>`. Subkey fingerprints are not needed.

- Use it with `--cert`, `--for`, `--signer` and `sq network search`.
- For another person's certificate the placeholder is written
  `<BOB_PRIMARY_FPR>` or `<RECIPIENT_PRIMARY_FPR>`.
- `sq key list` and `sq inspect --cert <PRIMARY_FPR>` show it.

## Table of contents

- [Fingerprints](#fingerprints)
- [Highlights](#highlights)
- [Quick start](#quick-start)
- [Generating keys](#generating-keys)
- [Listing and inspecting](#listing-and-inspecting)
- [Encrypting and decrypting](#encrypting-and-decrypting)
- [Signing and verifying](#signing-and-verifying)
- [Backup, export and import](#backup-export-and-import)
- [Trust and the Web of Trust](#trust-and-the-web-of-trust)
- [Network operations](#network-operations)
- [State, configuration and environment](#state-configuration-and-environment)
- [Scripting and compatibility](#scripting-and-compatibility)
- [License](#license)

## Highlights

- **Memory-safe implementation.** Written in Rust on top of `sequoia-openpgp`.
- **Post-quantum cipher suites.** Generate keys that combine ML-DSA signatures
  with Ed25519/Ed448 and ML-KEM encryption with X25519/X448.
- **Clear vocabulary.** Public *certs* and secret *keys* are handled by separate
  command groups instead of one overloaded "key" concept.
- **Separate stores.** Public certificates live in a *cert store*; secret keys
  are managed by a *key store*. Both can be relocated or disabled.
- **Built-in Web of Trust.** Authenticate certificates through `sq pki`, with
  provenance recorded for certificates fetched from the network.
- **Script-friendly.** A `--cli-version` option lets scripts request a
  semver-compatible command line interface.
- **Network aware.** Search and publish via keyservers, WKD and DANE.

## Quick start

```bash
# 1. Create a post-quantum key for yourself (no expiration)
sq key generate --own-key --profile rfc9580 --cipher-suite mldsa87-ed448 \
    --name Alice --email alice@example.org --expiration never

# 2. Find its primary fingerprint
sq key list

# 3. Share your public certificate
sq cert export --cert <PRIMARY_FPR> > alice.pgp

# 4. Import a friend's certificate, then mark it as trusted locally
sq cert import bob.pgp
sq pki link add --cert <BOB_PRIMARY_FPR> --all

# 5. Encrypt and sign a file for Bob
sq encrypt --for <BOB_PRIMARY_FPR> --signer <PRIMARY_FPR> --output secret.pgp secret.txt

# 6. Bob decrypts it
sq decrypt --output secret.txt secret.pgp
```

`sq key generate` requires either `--own-key` (your personal key: its user IDs
are marked authenticated and it becomes a trusted introducer) or
`--shared-key` (a group key: its user IDs are marked authenticated and it is
marked as a group key).

## Generating keys

```bash
sq key generate --own-key --profile rfc9580 --cipher-suite mldsa87-ed448 \
    --name Alice --email alice@example.org --expiration never
```

| Option | Meaning |
|---|---|
| `--own-key` / `--shared-key` | One of the two is required (see [Quick start](#quick-start)). |
| `--profile rfc9580` | Generate the key using the RFC 9580 profile. |
| `--cipher-suite <SUITE>` | Set the default algorithms for signing, authentication and encryption (see below). |
| `--name`, `--email` | User ID components. |
| `--expiration never` | Key never expires. Other values are listed by `--help`. |
| `--encryption-algorithm`, `--signing-algorithm` | Select the encryption and signing algorithms explicitly, for example `mlkem1024-x448` and `mldsa87-ed448`. |
| `--can-sign` / `--cannot-sign` | Allow or forbid signing capability. |
| `--can-authenticate` / `--cannot-authenticate` | Allow or forbid authentication capability. |
| `--can-encrypt` / `--cannot-encrypt` | Allow or forbid encryption capability. |

### Post-quantum cipher suites

`--cipher-suite` sets the default algorithms for all key capabilities:

| `--cipher-suite` | Signing (default) | Authentication (default) | Encryption (default) |
|---|---|---|---|
| `mldsa87-ed448` | `mldsa87-ed448` | `mldsa87-ed448` | `mlkem1024-x448` |
| `mldsa65-ed25519` | `mldsa65-ed25519` | `mldsa65-ed25519` | `mlkem768-x25519` |

For example, `--cipher-suite mldsa87-ed448` makes encryption use
`mlkem1024-x448`, while signing and authentication use `mldsa87-ed448`.

Run `sq key generate --help` to see every cipher suite available in your build.

### Adding a subkey

```bash
sq key subkey add --cert <PRIMARY_FPR> --can-encrypt universal --cipher-suite mldsa87-ed448
sq key subkey add --cert <PRIMARY_FPR> --can-sign              --cipher-suite mldsa87-ed448
sq key subkey add --cert <PRIMARY_FPR> --can-authenticate      --cipher-suite mldsa87-ed448
```

Pick one capability per subkey: `--can-encrypt universal`, `--can-sign` or
`--can-authenticate`.

### Rotating a key

```bash
sq key rotate --cert <PRIMARY_FPR>
```

Generates a new certificate based on the existing one, copies links, recreates
certifications and retires the old certificate.

## Listing and inspecting

```bash
# Secret keys you hold
sq key list

# Certificates that are authenticated
sq cert list

# Everything in the cert store, including unauthenticated certificates,
# and how authentication paths were found
sq cert list --gossip --show-paths

# Inspect a certificate, including the certifications made on it
sq inspect --cert <PRIMARY_FPR> --certifications

# Check a certificate for problems
sq cert lint --cert <PRIMARY_FPR>
```

`--gossip` shows certificates that are not authenticated. Adding `--unusable`
also shows bindings and certificates that are expired, revoked or not valid
under the current policy.

## Encrypting and decrypting

```bash
# Encrypt to a recipient, signed by you
sq encrypt --for <RECIPIENT_PRIMARY_FPR> --signer <PRIMARY_FPR> --output msg.pgp msg.txt

# Encrypt without signing
sq encrypt --for <RECIPIENT_PRIMARY_FPR> --without-signature --output msg.pgp msg.txt

# Choose a compression algorithm: zlib, zip or bzip2
sq encrypt --for <RECIPIENT_PRIMARY_FPR> --signer <PRIMARY_FPR> --compression zlib \
    --output msg.pgp msg.txt

# Read from standard input
echo "hello" | sq encrypt --for <RECIPIENT_PRIMARY_FPR> --signer <PRIMARY_FPR> > msg.pgp

# Decrypt (to a file or to standard output)
sq decrypt --output msg.txt msg.pgp
sq decrypt msg.pgp
```

Notes:

- Choose a signer with `--signer`, or skip signing with `--without-signature`.
- `--output` is optional; without it the result goes to standard output.
- `sq decrypt` does not let you choose which key to use. It tries the keys it
  can find that match the message.
- When designated signers are given to `sq decrypt`, `sq verify` or
  `sq download`, only those certificates are considered for signature
  verification. If none are given, the cert store is consulted.
- `sq decrypt` and `sq verify` delete the output file when they fail.

## Signing and verifying

A mode is required for both commands. Pick exactly one of `--message`,
`--cleartext` or `--signature-file`.

```bash
# Signed message (data and signature together)
sq sign --message --signer <PRIMARY_FPR> --output file.signed file.txt

# Cleartext signature
sq sign --cleartext --signer <PRIMARY_FPR> --output file.asc file.txt

# Separate signature file
sq sign --signature-file --signer <PRIMARY_FPR> --output file.sig file.tar
sq verify --signature-file file.sig file.tar
```

`sq sign --mode` selects between binary and text signatures. See
`sq sign --help` and `sq verify --help` for the exact designator options.

### Downloading and verifying a release

```bash
sq download --help
```

`sq download` fetches a file plus its signature and authenticates the result in
one step.

## Backup, export and import

```bash
# Secret key (contains private material: store it safely)
sq key export --cert <PRIMARY_FPR> > alice-secret.pgp
sq key import alice-secret.pgp

# Public certificate
sq cert export --cert <PRIMARY_FPR> > alice-public.pgp
sq cert import alice-public.pgp
```

For a full backup, also keep copies of the state directories listed in
[State, configuration and environment](#state-configuration-and-environment).

## Trust and the Web of Trust

`sq pki` answers the question "is this certificate really that person's?"

```bash
# Mark all bindings of a cert as trusted locally
sq pki link add --cert <PRIMARY_FPR> --all

# Also authorize the cert as an unconstrained trusted introducer
sq pki link authorize --unconstrained --cert <PRIMARY_FPR> --all

# Check whether a binding is authenticated, and why
sq pki authenticate --cert <PRIMARY_FPR> --email alice@example.org
sq pki path         --cert <PRIMARY_FPR> --email alice@example.org

# Search by user ID
sq pki lookup --email alice@example.org

# Publicly certify someone's binding, and review certifications
sq pki vouch add --help
sq pki vouch list --cert <PRIMARY_FPR>
```

Notes:

- `sq pki link add` records a local, private trust decision. `sq pki vouch add`
  creates a certification that can be shared.
- Keys you generate with `--own-key` are trusted introducers, and are certified
  by a per-host shadow certification authority.
- The certificate argument of `sq pki authenticate` and `sq pki identify` is the
  named option `--cert`, not a positional argument.

## Network operations

```bash
sq network search alice@example.org
sq network search <PRIMARY_FPR>
```

Certificates retrieved from a keyserver are cached locally, and their origin is
recorded as provenance information. See `sq network --help` for keyserver, WKD
and DANE publishing and retrieval.

## State, configuration and environment

By default `sq` keeps its data in two places on Linux:

| Path | Contents |
|---|---|
| `~/.local/share/pgp.cert.d` | The cert store (public certificates). |
| `~/.local/share/sequoia` | Other Sequoia state, including the key store and `sq` data. |

You can redirect or disable state:

```bash
sq --home /path/to/home ...
sq --cert-store=none ...
sq --key-store=none ...
sq --home=none ...        # disable all state unless re-enabled explicitly
```

`sq` also reads a configuration file that adjusts defaults such as the cipher
suite for new keys, the set of keyservers to query and the cryptographic
policy. Use `sq config --help` to see how to inspect and change it.

To evaluate signatures under the policy that applied at a past moment, use the
global `--policy-as-of` option.

## Scripting and compatibility

- Pass `--cli-version <X.Y.Z>` to request a semver-compatible command line
  interface. This protects scripts against breaking CLI changes in future
  releases.
- Prefer fingerprints (`--cert`, `--for`, `--signer`) over free-form strings in
  scripts.
- Use `--home` (or a temporary directory) for test runs so your real keys and
  certificates are never touched.

## License

`sq` is distributed under the **LGPL-2.0-or-later** license. See
[`LICENSE.txt`](https://gitlab.com/sequoia-pgp/sequoia-sq/-/blob/main/LICENSE.txt)
in the upstream repository for the authoritative text.

This README is an independent usage guide and is not an official Sequoia-PGP
document.
