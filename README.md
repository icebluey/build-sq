# sq — the Sequoia-PGP command line tool

`sq` is the command line frontend for [Sequoia-PGP](https://sequoia-pgp.org/), an
OpenPGP implementation written in Rust. It covers everyday OpenPGP work:
generating and managing keys (including post-quantum cipher suites),
encrypting, decrypting, signing, verifying, discovering certificates on the
network, and managing trust with a built-in Web of Trust.

> This document is an unofficial usage guide. Option names can change between
> releases, so confirm any command with `sq <subcommand> --help` before relying
> on it in scripts. `sq toc` lists every command and subcommand. See
> [Fingerprints](#fingerprints) for what each fingerprint placeholder means.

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

- **Memory-safe implementation.** Written in Rust.
- **Post-quantum cipher suites.** `mldsa65-ed25519` and `mldsa87-ed448`
  combine ML-DSA signatures with Ed25519/Ed448 and ML-KEM encryption with
  X25519/X448.
- **Separate stores.** Public certificates live in a *cert store*; secret keys
  are managed by a *key store*. Both can be relocated or disabled.
- **Built-in Web of Trust.** Authenticate certificates through `sq pki`.
- **Consistent designators.** Certificates are selected the same way
  everywhere: by fingerprint, user ID, email address, file, and so on.
- **Safe output handling.** `sq` refuses to overwrite existing files unless
  `--overwrite` is given, and restricts the permissions of files that contain
  secret material.
- **Script-friendly.** `--cli-version` lets scripts request a compatible
  command line interface.

## Quick start

```bash
# 1. Create a post-quantum key for yourself (no expiration)
sq key generate --own-key --profile rfc9580 --cipher-suite mldsa87-ed448 \
    --name Alice --email alice@example.org --expiration never

# 2. Find its primary fingerprint
sq key list

# 3. Share your public certificate
sq cert export --cert <PRIMARY_FPR> --output alice.pgp

# 4. Import a friend's certificate, then mark it as trusted locally
sq cert import bob.pgp
sq pki link add --cert <BOB_PRIMARY_FPR> --all

# 5. Encrypt and sign a file for Bob
sq encrypt --for <BOB_PRIMARY_FPR> --signer <PRIMARY_FPR> --output secret.pgp secret.txt

# 6. Bob decrypts it
sq decrypt --output secret.txt secret.pgp
```

`sq key generate` requires either `--own-key` or `--shared-key`, and at least
one of `--name`, `--email`, `--userid` or `--no-userids`.

Step 4 matters: `sq encrypt` only uses recipients whose certificates are fully
authenticated. A freshly imported certificate is not, until you link it with
`sq pki link add` or authenticate it through the Web of Trust.

## Generating keys

```bash
$ export SEQUOIA_HOME=$(mktemp -d)

$ sq key generate --own-key --profile rfc9580 --cipher-suite mldsa87-ed448 \
  --name Alice --email alice@example.org --expiration never

$ sq key generate --own-key --profile rfc9580 --signing-algorithm mldsa87-ed448 --encryption-algorithm mlkem1024-x448 \
  --name Alice --email alice@example.org --expiration never

# With Certification capability only
$ sq key generate --own-key --profile rfc9580 --signing-algorithm slhdsa256s \
  --cannot-sign --cannot-authenticate --cannot-encrypt --name Alice
```

By default the key is saved in the key store, and an emergency revocation
certificate is saved alongside it. With `--output <FILE>` the key is written to
a file instead, and `--rev-cert <FILE>` is then required.

| Option | Meaning |
|---|---|
| `--own-key` | Mark the key as your own. Its user IDs are authenticated and it becomes a fully trusted introducer. |
| `--shared-key` | Mark the key as shared, for example a shared mailbox. Its user IDs are authenticated, but it is not a trusted introducer. |
| `--name`, `--email`, `--userid` | Add user IDs. Each can be given more than once. Prefer `--name` and `--email` over a combined `--userid`. |
| `--no-userids` | Create a key without user IDs. |
| `--profile <PROFILE>` | OpenPGP standard for the key: `rfc4880` (current default) or `rfc9580`. |
| `--cipher-suite <SUITE>` | Default algorithms for the key (see below). |
| `--signing-algorithm <ALG>` | Override the algorithm for signing, authentication and certification keys. [possible values: rsa2k, rsa3k, rsa4k, dsa2k, dsa3k, cv25519, ed25519, ed448, nistp256, nistp384, nistp521, brainpoolp256, brainpoolp384, brainpoolp512, mldsa65-ed25519, mldsa87-ed448, slhdsa128s, slhdsa128f, slhdsa256s]|
| `--encryption-algorithm <ALG>` | Override the algorithm for encryption keys. [possible values: rsa2k, rsa3k, rsa4k, elgamal2k, elgamal3k, cv25519, x25519, x448, nistp256, nistp384, nistp521, brainpoolp256, brainpoolp384, brainpoolp512, mlkem768-x25519, mlkem1024-x448]|
| `--expiration <WHEN>` | An ISO 8601 date, a duration `N[ymwds]` (years, months, weeks, days, seconds), or `never`. The default is 3 years. |
| `--can-sign` / `--cannot-sign` | Add, or do not add, a signing-capable subkey (added by default). |
| `--can-authenticate` / `--cannot-authenticate` | Add, or do not add, an authentication-capable subkey (added by default). |
| `--can-encrypt <PURPOSE>` / `--cannot-encrypt` | Add, or do not add, an encryption-capable subkey. `PURPOSE` is `transport`, `storage` or `universal` (the default). |
| `--without-password` / `--new-password-file <FILE>` | Do not protect the secret key material with a password, or read the password from a file. |
| `--output <FILE>`, `--rev-cert <FILE>` | Write the key and its revocation certificate to files instead of the key store. |

### Cipher suites

`--cipher-suite` accepts: `rsa2k`, `rsa3k`, `rsa4k`, `cv25519` (the default),
`cv448`, `mldsa65-ed25519` and `mldsa87-ed448`.

For the post-quantum suites, the suite sets the default algorithm for every
key capability:

| `--cipher-suite` | Certification, signing, authentication | Encryption |
|---|---|---|
| `mldsa87-ed448` | `mldsa87-ed448` | `mlkem1024-x448` |
| `mldsa65-ed25519` | `mldsa65-ed25519` | `mlkem768-x25519` |

For example, `--cipher-suite mldsa87-ed448` makes encryption use
`mlkem1024-x448`, while signing and authentication use `mldsa87-ed448`.
`--signing-algorithm` and `--encryption-algorithm` override these defaults.

Run `sq key generate --help` for the full list of algorithm names.

### Adding a subkey

```bash
sq key subkey add --cert <PRIMARY_FPR> --cipher-suite mldsa87-ed448 --can-encrypt universal
sq key subkey add --cert <PRIMARY_FPR> --cipher-suite mldsa87-ed448 --can-sign
sq key subkey add --cert <PRIMARY_FPR> --cipher-suite mldsa87-ed448 --can-authenticate
```

At least one of `--can-encrypt`, `--can-sign` and `--can-authenticate` is
required, but they are mutually exclusive: a subkey can have only one of
these capabilities.

### Rotating a key

```bash
sq key rotate --cert <PRIMARY_FPR>
```

Generates a new certificate based on the existing one, copies links, recreates
certifications and retires the old certificate.

## Listing and inspecting

```bash
# Secret keys held in the key store
sq key list

# Authenticated bindings of certificates and user IDs
sq cert list

# Filter by fingerprint or key ID, or by a pattern matched against user IDs
sq cert list <PRIMARY_FPR>
sq cert list @example.org
sq cert list --cert-email alice@example.org

# Include unauthenticated certificates, and show how authentication paths were found
sq cert list --gossip --show-paths

# Inspect a certificate, including third-party certifications
sq inspect --cert <PRIMARY_FPR> --certifications

# Inspect a file
sq inspect alice.pgp

# Check a certificate for problems
sq cert lint --cert <PRIMARY_FPR>
```

Notes:

- `sq cert list` shows only usable, authenticated bindings by default.
  `--gossip` also shows unauthenticated ones, and `--unusable` (which requires
  `--gossip`) also shows expired, revoked or policy-invalid ones.
- A fingerprint or key ID is self-authenticating, so `sq cert list --cert
  <PRIMARY_FPR>` considers that certificate authenticated without checking any
  user IDs.
- If a query matches nothing, `sq cert list` exits with a non-zero status.

## Encrypting and decrypting

```bash
# Encrypt to a recipient, signed by you
sq encrypt --for <RECIPIENT_PRIMARY_FPR> --signer <PRIMARY_FPR> --output msg.pgp msg.txt

# Encrypt without signing
sq encrypt --for <RECIPIENT_PRIMARY_FPR> --without-signature --output msg.pgp msg.txt

# Several recipients
sq encrypt --for <RECIPIENT_PRIMARY_FPR> --for <BOB_PRIMARY_FPR> \
    --signer <PRIMARY_FPR> --output msg.pgp msg.txt

# Read from standard input
echo "hello" | sq encrypt --for <RECIPIENT_PRIMARY_FPR> --signer <PRIMARY_FPR> --output msg.pgp

# Decrypt (to a file or to standard output)
sq decrypt --output msg.txt msg.pgp
sq decrypt msg.pgp
```

`sq encrypt` options:

| Option | Meaning |
|---|---|
| `--for <FPR>` | Recipient. Also `--for-email`, `--for-userid`, `--for-file` and `--for-self`. |
| `--signer <FPR>` | Signer. Also `--signer-email`, `--signer-userid`, `--signer-file` and `--signer-self`. |
| `--without-signature` | Do not sign. Either a signer or this option is required. |
| `--with-password` / `--with-password-file <FILE>` | Also encrypt to a password. |
| `--compression <KIND>` | `none`, `pad` (the default), `zip`, `zlib` or `bzip2`. |
| `--encrypt-for <PURPOSE>` | Which keys to consider: `transport`, `storage` or `universal` (the default). |
| `--binary` | Emit binary data instead of ASCII armor. |
| `--output <FILE>` | Output file. Defaults to standard output. |

Notes:

- Recipients must be fully authenticated; see [Trust and the Web of
  Trust](#trust-and-the-web-of-trust).
- `sq decrypt` has no option to pick a key from the key store. It uses the keys
  it can access, or prompts for a password. To use a particular key, supply it
  as a file with `--recipient-file <KEY_FILE>`.
- To verify signatures while decrypting, designate signers with `--signer`,
  `--signer-file` and similar options. `--signatures <N>` sets how many valid
  signatures are required.
- If verification fails or tampering is detected, `sq decrypt` exits with an
  error and deletes the output file. If the output was sent to standard
  output, the last 25 MiB of the message are withheld, so a message smaller than
  that produces no output.

## Signing and verifying

A mode is required for both commands.

```bash
# Signed message (data and signature together)
# Encapsulates the file content and digital signature together in a single message.
sq sign --message --signer <PRIMARY_FPR> --output file.signed file

# Output:
-----BEGIN PGP MESSAGE-----

wtIdB...
-----END PGP MESSAGE-----

- Original content: Anyone can read it using `gpg -o file -d file.signed`.
- Digital signature: Anyone with Alice's public key can verify it.
- Confidentiality: None. The content is publicly accessible.
```
```
# Cleartext signature
# Place the original text content and digital signature in a single file.
sq sign --cleartext --signer <PRIMARY_FPR> --output file.asc file

# Output:
-----BEGIN PGP SIGNED MESSAGE-----

original text content

-----BEGIN PGP SIGNATURE-----

wtIdB...
-----END PGP SIGNATURE-----
```
```
# Detached signature: --signature-file takes the path of the signature file
sq sign --signer <PRIMARY_FPR> --signature-file file.sig file

# Output:
-----BEGIN PGP SIGNATURE-----

wtIdB...
-----END PGP SIGNATURE-----
```
```
# Verify
sq verify --message file.signed
sq verify --cleartext file.asc
sq verify --signature-file file.sig file
```

Notes:

- For `sq sign`, pick one of `--message`, `--cleartext` or
  `--signature-file <SIG>`. `--signature-file` cannot be combined with
  `--output`.
- For `sq verify`, `--signature-file <SIG>` is the detached signature to
  check, and the positional argument is the signed data. Since 1.5.0,
  `--message` rejects cleartext signatures and `--cleartext` rejects inline
  messages.
- `sq sign --mode text` creates text-mode signatures. The default is `binary`.
  `--cleartext` cannot be combined with `--mode`.
- `--append` adds a signature to an existing one, and `--merge <SIGNED-MESSAGE>`
  merges signatures from two messages.
- `sq verify` considers a signature authenticated if the signer is given with
  `--signer-file`, or if the signer can be authenticated through the Web of
  Trust.
- `--signatures <N>` sets the required number of valid signatures (default 1).
- If verification fails, `sq verify` exits with an error and deletes the output
  file. If the output was sent to standard output, the last 25 MiB are
  withheld, as for `sq decrypt`.

### Downloading and verifying a release

```bash
sq download --help
```

`sq download` fetches a file plus its signature and authenticates the result in
one step.

## Backup, export and import

```bash
# Secret keys: all secret key material of the certificate (primary key and subkeys)
sq key export --cert <PRIMARY_FPR> --output alice-secret.pgp
sq key import alice-secret.pgp

# Public certificate
sq cert export --cert <PRIMARY_FPR> --output alice-public.pgp
sq cert import alice-public.pgp

# Every certificate in the cert store
sq cert export --all --output all-certs.pgp
```

Notes:

- `sq key export` writes secret key material; keep the output safe. To export
  one particular key rather than the whole certificate, use
  `sq key subkey export`.
- Links created with `sq pki link` are non-exportable, so a normal
  `sq cert export` leaves them out. Add `--local` to include non-exportable
  signatures, for example to synchronize your own devices.
- `sq cert export` requires a designator such as `--cert`, or `--all`.
- `sq` does not overwrite an existing output file unless `--overwrite` is
  given.

For a full backup, also keep copies of the state directories listed in
[State, configuration and environment](#state-configuration-and-environment).

## Trust and the Web of Trust

`sq pki` answers the question "is this certificate really that person's?"

```bash
# Consider all bindings of a certificate authentic (a local link)
sq pki link add --cert <PRIMARY_FPR> --all

# Make a certificate a trusted introducer (a CA)
sq pki link authorize --unconstrained --cert <PRIMARY_FPR> --all

# Check whether a binding is authenticated, and why
sq pki authenticate --cert <PRIMARY_FPR> --email alice@example.org
sq pki path         --cert <PRIMARY_FPR> --email alice@example.org

# Search by user ID
sq pki lookup --email alice@example.org

# Publicly certify someone's binding, and review certifications
sq pki vouch add --help
sq pki vouch list --cert <PRIMARY_FPR>

# Retract a link
sq pki link retract --help
```

Notes:

- `sq pki link add` records a local decision that a binding is authentic. It
  does not make the certificate a trusted introducer. The resulting
  certification is non-exportable and never expires unless `--expiration` or
  `--temporary` is given.
- `sq pki link authorize` makes a certificate a trusted introducer. It requires
  at least one constraint: `--unconstrained`, `--domain <DOMAIN>` or
  `--regex <REGEX>`. `--depth` limits further delegation and `--amount` sets
  the degree of trust.
- `sq pki vouch add` creates a third-party certification, made by the
  certificate you designate with `--certifier`. Unlike a link, it can be
  shared.
- Keys you generate with `--own-key` are trusted introducers.
- The certificate argument of `sq pki authenticate` and `sq pki identify` is the
  named option `--cert`, not a positional argument.

## Network operations

```bash
sq network search alice@example.org
sq network search <PRIMARY_FPR>
sq network search https://example.org/alice.pgp
```

The query can be a fingerprint, a key ID, an email address or an HTTPS URL.
Useful options include `--server <URL>` (repeatable), `--use-wkd`, `--use-dane`
and `--iterations`. Certificates retrieved from a keyserver are cached locally,
and their origin is recorded as provenance information. See
`sq network --help` for keyserver, WKD and DANE publishing and retrieval.

DANE lookups depend on the `dane-client` build feature (introduced in 1.5.1).

## State, configuration and environment

By default `sq` keeps its data in the per-user Sequoia directories. On Linux:

| Path | Contents |
|---|---|
| `~/.local/share/pgp.cert.d` | The cert store (public certificates). |
| `~/.local/share/sequoia` | Other Sequoia state, including the key store and the revocation certificates generated by `sq key generate`. |
| `~/.config/sequoia/sq/config.toml` | The configuration file. |

You can redirect or disable state:

```bash
sq --home /path/to/home ...
sq --cert-store=none ...
sq --key-store=none ...
sq --home=none ...        # do not use a home directory
```

| Option | Environment variable |
|---|---|
| `--home <PATH>` | `SEQUOIA_HOME` |
| `--key-store <PATH>` | `SEQUOIA_KEY_STORE` |
| `--cert-store <PATH>` | `SEQUOIA_CERT_STORE`, or `PGP_CERT_D` for the default cert store |

Use `default` as the value to explicitly select the default location, and
`none` to use no such store. Use a scratch home, for example
`sq --home "$(mktemp -d)" ...`, to experiment without touching your real keys
and certificates.

The configuration file adjusts defaults such as the cipher suite for new keys,
the OpenPGP profile, the key servers to query, and the certificates used by
`--for-self` and `--signer-self`. Use `sq config --help` to see how to inspect
and change it.

Other global options worth knowing:

| Option | Meaning |
|---|---|
| `--overwrite` | Overwrite existing output files. |
| `--time <TIME>` | Set the reference time (ISO 8601). |
| `--policy-as-of <TIME>` | Use the cryptographic policy as of the given time. |
| `--trust-root <FPR>` | Treat a certificate as a trust root. |
| `--batch` | Never prompt. |
| `--verbose`, `--quiet` | Change the amount of output. |

## Scripting and compatibility

- `--cli-version <X.Y.Z>` makes `sq` fail unless it implements a compatible
  command line interface. It must be the first option on the command line, and
  must be given on every call:
  `sq --cli-version 1.5.1 encrypt ...`. It is stable since 1.2.0.
- Prefer fingerprints (`--cert`, `--for`, `--signer`) over free-form strings in
  scripts.
- Use `--batch` so that scripts never block on a prompt.
- When `sq` is interrupted by a closed pipe it exits quietly with status
  128 + SIGPIPE instead of panicking.

## License

`sq` is distributed under the **LGPL-2.0-or-later** license. See
[`LICENSE.txt`](https://gitlab.com/sequoia-pgp/sequoia-sq/-/blob/main/LICENSE.txt)
in the upstream repository for the authoritative text.

This README is an independent usage guide and is not an official Sequoia-PGP
document.
