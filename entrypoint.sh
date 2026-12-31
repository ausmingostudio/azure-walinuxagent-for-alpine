#!/bin/sh
set -e

apk update

mkdir -p /home/builder/.abuild /home/builder/packages /tmp/build

cp "/work/${KEY_NAME}" /home/builder/.abuild/
cp "/work/${KEY_NAME}.pub" /home/builder/.abuild/
cp "/work/${KEY_NAME}.pub" /etc/apk/keys/

cat << EOF > /home/builder/.abuild/abuild.conf
PACKAGER_PRIVKEY="/home/builder/.abuild/${KEY_NAME}"
REPODEST="/home/builder/packages"
EOF

cp /work/APKBUILD /work/waagent.initd /tmp/build/
sed -i "s/^pkgver=.*/pkgver=${TARGET_VER}/" /tmp/build/APKBUILD
chown -R builder:builder /tmp/build /home/builder/.abuild /home/builder/packages

su builder -c 'cd /tmp/build && abuild checksum && abuild -rf'

# Copy built .apk files into both x86_64 and aarch64 repository directories
for ARCH in x86_64 aarch64 noarch; do
  mkdir -p "/work/repo_site/v${ALPINE_VER}/main/${ARCH}"
  find /home/builder/packages -name '*.apk' -exec cp -f {} "/work/repo_site/v${ALPINE_VER}/main/${ARCH}/" \;
done

# Prune old versions and rebuild signed APKINDEX.tar.gz in every architecture folder
for ARCH_DIR in /work/repo_site/v*/main/*; do
  if [ -d "$ARCH_DIR" ] && ls "$ARCH_DIR"/*.apk >/dev/null 2>&1; then
    cd "$ARCH_DIR"

    ls walinuxagent-[0-9]*.apk 2>/dev/null | sort -Vr | tail -n +$((KEEP_COUNT + 1)) | while read -r old_pkg; do
      ver_suffix=${old_pkg#walinuxagent-}
      echo "Cleaning up old version: walinuxagent-${ver_suffix} and walinuxagent-openrc-${ver_suffix}"
      rm -f "walinuxagent-${ver_suffix}" "walinuxagent-openrc-${ver_suffix}"
    done

    echo "Rebuilding index: $ARCH_DIR"
    rm -f APKINDEX.tar.gz
    apk index -o APKINDEX.tar.gz *.apk
    abuild-sign -k "/home/builder/.abuild/${KEY_NAME}" APKINDEX.tar.gz
  fi
done
