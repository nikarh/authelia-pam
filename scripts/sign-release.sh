#!/usr/bin/env bash
# Publish's sign job: the only place the signing key is used. Runs nothing but coreutils and gpg, on files the other
# jobs hand over.
#
#   scripts/sign-release.sh <release files dir> <out dir>
#
# Writes <out>/SHA256SUMS (the checksums of the release files) and SHA256SUMS.asc, its detached signature.
#
# Needs the key in gpg's keyring, its passphrase in GPG_PASSPHRASE.
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "usage: $0 <release files dir> <out dir>" >&2
  exit 2
fi
release=$1 out=$2
mkdir -p "${out}"

gpg_() { gpg --batch --yes --pinentry-mode loopback --passphrase-fd 0 "$@" <<<"${GPG_PASSPHRASE}"; }

(cd "${release}" && sha256sum -- *) >"${out}/SHA256SUMS"
gpg_ --armor --detach-sign --output "${out}/SHA256SUMS.asc" "${out}/SHA256SUMS"
cat "${out}/SHA256SUMS"
