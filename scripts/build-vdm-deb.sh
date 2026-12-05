#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

[[ $# == 3 ]] || { echo "Usage: $0 VERSION UBUNTU_VERSION OUTPUT_DIR" >&2; exit 2; }
version=$1
ubuntu=$2
output=$3
[[ $ubuntu == 24.04 || $ubuntu == 26.04 ]]
case "$version" in
    0~vdm-baseline | 0~vdm-next) ;;
    *)
        [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
        [[ $version == "$(tr -d '[:space:]' < VERSION)" ]] || {
            echo 'The package version must match the application version.' >&2
            exit 2
        }
        ;;
esac

export SOURCE_DATE_EPOCH
SOURCE_DATE_EPOCH=$(git log -1 --format=%ct)
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
chmod 0755 "$stage"
install -d "$stage/DEBIAN" "$stage/usr/bin" "$stage/usr/share/doc/octomailtest"
install -m 0644 LICENSE "$stage/usr/share/doc/octomailtest/copyright"
install -d "$stage/usr/lib/octomailtest/lib"
install -m 0755 src/mail src/imap "$stage/usr/lib/octomailtest/"
install -m 0644 lib/*.sh "$stage/usr/lib/octomailtest/lib/"
for command in mail imap; do
    cat >"$stage/usr/bin/octomailtest-$command" <<EOF
#!/bin/sh
exec /usr/lib/octomailtest/$command "\$@"
EOF
    chmod 0755 "$stage/usr/bin/octomailtest-$command"
done

cat >"$stage/DEBIAN/control" <<EOF
Package: octomailtest
Version: $version
Architecture: amd64
Maintainer: OctoLeo <5607939+Llewellynvdm@users.noreply.github.com>
Section: utils
Priority: optional
Depends: bash, ca-certificates, openssl, dnsutils, netcat-openbsd, coreutils, jq, swaks, libnet-ssleay-perl
Homepage: https://github.com/octoleo/octomailtest
Description: Diagnose SMTP and IMAP connectivity and authentication
EOF

mkdir -p -- "$output"
name="octomailtest_${version}_ubuntu${ubuntu}_amd64.deb"
dpkg-deb --root-owner-group -Zgzip --build "$stage" "$output/$name"
(cd -- "$output" && sha256sum -- "$name" >"SHA256SUMS-ubuntu$ubuntu")
