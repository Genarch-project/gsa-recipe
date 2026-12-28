# Security model

This project is a package-building workspace, not a sandbox. A `PKGBUILD` is
executable shell code running with makepkg's privileges and network access: it
may download remote content, run build hooks, and install files. Review every
recipe change before building it, especially when the source or maintainer is
unfamiliar — even metadata discovery can evaluate top-level recipe code.

## Trust boundaries

Read the [engine security model](https://github.com/Genarch-project/gsa-pm/blob/main/SECURITY.md)
for GSA privilege, install transactions, and engine source-verification
policy. Review the staged install plan before allowing it to modify the
system.

Preserve source checksums and the signed-source requirements in
[the recipe contribution guide](CONTRIBUTING.md#source-verification-and-signing-keys).
Verify signer fingerprints against keys published by the upstream maintainer
before trusting them.

## Never commit

Upstream source clones and trees, release archives, downloaded signatures,
PGP key caches, build/staging output, generated profiles, host logs, and
credentials — tokens, private keys, `.env` files, encrypted CI files. Recipe
checksums and key fingerprints stay; downloaded key material does not. Keep
the state root and the build cache private if they contain logs, command
lines, credentials, or proprietary source paths. Rotate a credential
immediately if it was exposed.

## Reporting

Use the private channel in the [Genarch security policy](https://github.com/Genarch-project/.github/blob/main/SECURITY.md)
to report a suspected secret, malicious recipe change, unsafe install behavior,
or source-integrity issue. Include the affected package, recipe revision or
catalog digest, and relevant verification output with private paths and
credentials removed.
