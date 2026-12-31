ARG ALPINE_VER=3.25
FROM alpine:${ALPINE_VER}

# Install build tools and configure the builder user once at image build time
RUN apk add --no-cache alpine-sdk sudo && \
    adduser -D builder && \
    addgroup builder abuild && \
    echo 'builder ALL=(ALL) NOPASSWD: ALL' >> /etc/sudoers

WORKDIR /work

# Runtime build, prune, and index script
CMD ["sh", "-e", "-c", "\
  mkdir -p /home/builder/.abuild /tmp/build && \
  cp /work/${KEY_NAME} /home/builder/.abuild/ && \
  cp /work/${KEY_NAME}.pub /home/builder/.abuild/ && \
  cp /work/${KEY_NAME}.pub /etc/apk/keys/ && \
  echo \"PACKAGER_PRIVKEY=\\\"/home/builder/.abuild/${KEY_NAME}\\\"\" > /home/builder/.abuild/abuild.conf && \
  cp /work/APKBUILD /work/waagent.initd /tmp/build/ && \
  sed -i \"s/^pkgver=.*/pkgver=${TARGET_VER}/\" /tmp/build/APKBUILD && \
  chown -R builder:builder /tmp/build /home/builder/.abuild && \
  su builder -c 'cd /tmp/build && abuild checksum && abuild -r' && \
  for ARCH in x86_64 aarch64; do \
    find /home/builder/packages /${ARCH} -name '*.apk' -exec cp -f {} /work/repo_site/v${ALPINE_VER}/main/${ARCH}/ \\; 2>/dev/null || true; \
  done && \
  for ARCH_DIR in /work/repo_site/v*/main/*; do \
    if [ -d \"$ARCH_DIR\" ] && ls \"$ARCH_DIR\"/*.apk >/dev/null 2>&1; then \
      cd \"$ARCH_DIR\"; \
      ls walinuxagent-[0-9]*.apk 2>/dev/null | sort -Vr | tail -n +$((KEEP_COUNT + 1)) | while read -r old_pkg; do \
        ver_suffix=${old_pkg#walinuxagent-}; \
        echo \"Cleaning up old version: walinuxagent-${ver_suffix} and walinuxagent-openrc-${ver_suffix}\"; \
        rm -f \"walinuxagent-${ver_suffix}\" \"walinuxagent-openrc-${ver_suffix}\"; \
      done; \
      echo \"Rebuilding index: $ARCH_DIR\"; \
      rm -f APKINDEX.tar.gz; \
      apk index -o APKINDEX.tar.gz *.apk; \
      abuild-sign -k /home/builder/.abuild/${KEY_NAME} APKINDEX.tar.gz; \
    fi; \
  done \
"]
