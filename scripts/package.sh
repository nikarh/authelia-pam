#!/usr/bin/env bash
# A release build of authelia-pam and its archive, out/authelia-pam-<target>-<tag>-<provider>.tar.gz, flat
# (`tar xz authelia-pam` extracts the binary): the binary, the README, the changelog and the licenses; and the SBOM of
# the archive, <archive>.spdx.json. The binary carries the list of crates it was built from (cargo-auditable's .dep-v0
# section), which `cargo audit bin`, Syft, Trivy and Grype read; the SBOM is Syft's reading of it.
#
#   scripts/package.sh <target> <openssl|rustls> <tag>
#
# <target>: x86_64 or aarch64, unknown-linux-gnu or unknown-linux-musl. The glibc builds are built natively, on a
# machine of that architecture (the OpenSSL one links the system's OpenSSL: libssl.so.3 on the runners); the musl
# builds are static, built with zig, on any. Needs cargo-auditable and syft, and zig and cargo-zigbuild for musl (mise
# run package installs them), and jq.
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ $# -ne 3 ]]; then
  echo "usage: $0 <target> <openssl|rustls> <tag>" >&2
  exit 2
fi
target=$1 provider=$2 tag=$3
case "${target}" in
  x86_64-unknown-linux-gnu | aarch64-unknown-linux-gnu | x86_64-unknown-linux-musl | aarch64-unknown-linux-musl) ;;
  *) echo "unknown target: ${target}" >&2 && exit 2 ;;
esac
case "${provider}" in
  openssl | rustls) ;;
  *) echo "unknown TLS provider: ${provider}" >&2 && exit 2 ;;
esac
[[ ${target} != *-musl || ${provider} == rustls ]] || { echo "the musl builds use rustls" >&2 && exit 2; }
[[ ${tag} =~ ^(v[0-9]+\.[0-9]+\.[0-9]+|latest)$ ]] || { echo "unexpected tag: ${tag}" >&2 && exit 2; }
arch=${target%%-*}

version=$(cargo pkgid | sed 's/.*[#@]//')${AUTHELIA_PAM_VERSION_SUFFIX:-}
mtime=$(git log -1 --format=%ct 2>/dev/null || echo 0)
rustup target add "${target}" >/dev/null
if [[ ${target} == *-musl ]]; then
  # cargo auditable runs `cargo zigbuild` with itself as rustc's wrapper, which embeds the dependency list.
  cargo auditable zigbuild --locked --release --target "${target}" --features "${provider}"
else
  [[ ${arch} == "$(uname -m)" ]] || { echo "${target} is built on ${arch}, this is $(uname -m)" >&2 && exit 2; }
  cargo auditable build --locked --release --target "${target}" --features "${provider}"
fi
binary=target/${target}/release/authelia-pam

# grep reads to the end in these checks: with -q it stops at the first match, and the command writing to it, cut off,
# fails the pipeline under pipefail.
readelf -SW "${binary}" | grep ' \.dep-v0 ' >/dev/null || { echo "${binary} has no dependency list" >&2 && exit 1; }
needed=$(readelf -dW "${binary}" | sed -n 's/.*(NEEDED).*\[\(.*\)\]$/\1/p')
if [[ ${target} == *-musl ]]; then
  if readelf -lW "${binary}" | grep INTERP >/dev/null; then echo "${binary} isn't static" >&2 && exit 1; fi
elif [[ ${provider} == openssl ]]; then
  grep '^libssl\.so\.' <<<"${needed}" >/dev/null || { echo "${binary} doesn't link the system's OpenSSL" >&2 && exit 1; }
else
  if grep '^libssl' <<<"${needed}" >/dev/null; then echo "${binary} links OpenSSL" >&2 && exit 1; fi
fi
if [[ ${arch} == "$(uname -m)" ]]; then
  reported=$("${binary}" --version | awk '{print $2}')
  [[ ${reported} == "${version}" ]] || { echo "${binary} is ${reported}, expected ${version}" >&2 && exit 1; }
fi

name=authelia-pam-${target}-${tag}-${provider}
stage=target/package/${name}
rm -rf "${stage}"
mkdir -p "${stage}" out
install -m 0755 "${binary}" "${stage}/authelia-pam"
install -m 0644 README.md CHANGELOG.md LICENSE-MIT LICENSE-APACHE "${stage}/"
# The same files give the same archive: no owner, times or order of the machine it was made on.
tar -C "${stage}" --owner=0 --group=0 --numeric-owner --sort=name --mtime="@${mtime}" -c authelia-pam README.md \
  CHANGELOG.md LICENSE-MIT LICENSE-APACHE | gzip -9n >"out/${name}.tar.gz"
sbom=out/${name}.tar.gz.spdx.json
SYFT_CHECK_FOR_APP_UPDATE=false syft scan -q "out/${name}.tar.gz" -o "spdx-json=${sbom}"
jq -e '[.packages[] | select(.name == "authelia-pam")] | length == 1' "${sbom}" >/dev/null ||
  { echo "${sbom} doesn't list the authelia-pam crate" >&2 && exit 1; }
ls -l "out/${name}.tar.gz" "${sbom}"
