# Azure WA Linux Agent for Alpine Linux

## Installation

For instructions on installing the package, see the [installation guide](https://ausmingostudio.github.io/azure-walinuxagent-for-alpine/).

# Azure Linux VM Agent (`WALinuxAgent`) for Alpine Linux

[![Build & Publish Alpine APK Repo](https://github.com)](https://github.com)

Automated build pipeline and hosted Alpine Linux APK repository for the Microsoft [Azure Linux VM Agent (`WALinuxAgent`)](https://github.com), complete with OpenRC service integration (`walinuxagent-openrc`).

---

## 📦 Hosted APK Repository

Browse available packages and version history on the repository index page:  
👉 **[installation guide](https://ausmingostudio.github.io/azure-walinuxagent-for-alpine/)**

### Quick Installation (Alpine 3.25)

Run the following commands on your Alpine Linux VM to trust the signing key, add the repository, and install the agent:

```sh
# 1. Download and trust the repository signing public key (one-time setup)
sudo wget -P /etc/apk/keys/ https://ausmingostudio.github.io/azure-walinuxagent-for-alpine/keys/azure-walinuxagent-rsa.pub

# 2. Add the repository to /etc/apk/repositories
sudo echo "https://ausmingostudio.github.io/azure-walinuxagent-for-alpine/v3.25/main" >> /etc/apk/repositories

# 3. Update index and install WALinuxAgent (automatically pulls walinuxagent-openrc and dependencies)
sudo apk update && apk add walinuxagent

# 4. Enable and start the OpenRC daemon
sudo rc-update add waagent default
sudo rc-service waagent start
```

### Installing or Downgrading Specific Versions

Because the repository retains historical releases, you can list all available versions and pin a specific build if needed:

```sh
# List all available versions in the repository
sudo apk search -v walinuxagent

# Install a specific version
sudo apk add walinuxagent=2.16.0.2-r0
```

---

## ⚙️ GitHub Actions Automation

The workflow (`.github/workflows/build-apk.yml`) runs automatically every Monday at `02:00 UTC` to check for new upstream `WALinuxAgent` releases, builds signed `.apk` packages inside an Alpine container, syncs existing packages from GitHub Pages, prunes outdated builds, and republishes the updated `APKINDEX.tar.gz`.

### Manual Workflow Dispatch Inputs

You can trigger a build manually via **Actions → Build & Publish Alpine APK Repo → Run workflow** with the following optional parameters:

| Input Parameter  | Default                     | Description                                                                                                             |
| :--------------- | :-------------------------- | :---------------------------------------------------------------------------------------------------------------------- |
| `version`        | _(Latest upstream release)_ | Specific `WALinuxAgent` tag version to build (e.g., `2.16.0.2`). Leave blank to fetch the latest release automatically. |
| `alpine_version` | `3.25`                      | Target Alpine Linux container version used for building and directory indexing (e.g., `3.25`, `edge`).                  |
| `keep_versions`  | `20`                        | Maximum number of historical versions to retain per architecture directory before pruning older `.apk` files.           |

---

## 🛠️ Building a Custom Azure VHD Image (Alpine 3.25)

To build a generalized, Azure-compliant Fixed VHD image from scratch using `alpine-make-vm-image`:

### 1. Prerequisites (on an Ubuntu/Debian build host)

```bash
sudo apt-get update && sudo apt-get install -y qemu-utils parted kpartx curl
curl -LO https://githubusercontent.com/alpinelinux/alpine-make-vm-image
chmod +x alpine-make-vm-image
```

### 2. Create the Provisioning Script (`setup-azure.sh`)

```bash
cat << 'EOF' > setup-azure.sh
#!/bin/sh
set -ex

# 1. Enable Serial Console for Azure Boot Diagnostics / Serial Console
sed -i 's/^#ttyS0/ttyS0/' /etc/inittab
echo "ttyS0" >> /etc/securetty

# 2. Load Azure Hyper-V kernel modules
cat << 'MODULES' >> /etc/modules
hv_vmbus
hv_storvsc
hv_netvsc
hv_utils
MODULES

# 3. Configure DHCP networking
cat << 'NET' > /etc/network/interfaces
auto lo
iface lo inet loopback

auto eth0
iface eth0 inet dhcp
NET
rc-update add networking boot

# 4. Harden SSH configuration (key-based auth only)
apk add --no-cache openssh-server
sed -i 's/^#PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
sed -i 's/^#PermitRootLogin.*/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config
rc-update add sshd default

# 5. Add this APK repository and install WALinuxAgent
REPO_URL="https://ausmingostudio.github.io/azure-walinuxagent-for-alpine"
wget -P /etc/apk/keys/ "\${REPO_URL}/keys/azure-walinuxagent-rsa.pub"
echo "\${REPO_URL}/v3.25/main" >> /etc/apk/repositories

apk update
apk add walinuxagent
rc-update add waagent default

# 6. Configure Azure ephemeral resource disk & swap
sed -i 's/^ResourceDisk.Format=.*/ResourceDisk.Format=y/' /etc/waagent.conf
sed -i 's/^ResourceDisk.Filesystem=.*/ResourceDisk.Filesystem=ext4/' /etc/waagent.conf
sed -i 's/^ResourceDisk.MountPoint=.*/ResourceDisk.MountPoint=\/mnt\/resource/' /etc/waagent.conf
sed -i 's/^ResourceDisk.EnableSwap=.*/ResourceDisk.EnableSwap=y/' /etc/waagent.conf
sed -i 's/^ResourceDisk.SwapSizeMB=.*/ResourceDisk.SwapSizeMB=2048/' /etc/waagent.conf

# 7. Deprovision the image for Azure capture
waagent -deprovision+user -force

# 8. Clean up caches and history
rm -rf /var/cache/apk/* /root/.ash_history
EOF
chmod +x setup-azure.sh
```

### 3. Build Raw Image and Convert to Azure Fixed VHD

```bash
# Build a 2GB Alpine 3.25 raw disk image using linux-virt (includes Hyper-V drivers)
sudo ./alpine-make-vm-image \
  --image-format raw \
  --image-size 2G \
  --repositories-file /dev/null \
  --mirror-uri https://alpinelinux.org \
  --branch v3.25 \
  --packages "linux-virt alpine-base" \
  --serial-console \
  --kernel-cmdline "console=tty0 console=ttyS0,115200n8 earlyprintk=ttyS0,115200 rootdelay=300" \
  --script-chroot \
  alpine-3.25-azure.raw -- ./setup-azure.sh

# Convert to Fixed VHD format (1MB aligned, required by Azure)
qemu-img convert -f raw -o subformat=fixed,force_size -O vpc \
  alpine-3.25-azure.raw alpine-3.25-azure.vhd
```

### 4. Deprovisioning an Existing Running Alpine VM

If you are capturing an image from an already-running Alpine VM on Azure, run the following commands immediately before shutting down:

```sh
waagent -deprovision+user -force
rm -rf /var/lib/dhcp/* /var/log/waagent.log /var/log/messages /root/.ash_history
history -c
poweroff
```

> **Note:** Do not restart the VM after running `waagent -deprovision+user`, as doing so will regenerate host SSH keys and machine-specific state.

---

## 📄 License

The packaging scripts and workflow configuration in this repository are provided under the MIT License. `WALinuxAgent` is licensed under the [Apache License 2.0](https://github.com) by Microsoft Corporation.
