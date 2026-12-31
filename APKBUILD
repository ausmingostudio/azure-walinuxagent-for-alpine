# Maintainer: GitHub Actions <actions@github.com>
pkgname=walinuxagent
pkgver=2.16.0.2
pkgrel=0
pkgdesc="Microsoft Azure Linux VM Agent"
url="https://github.com/Azure/WALinuxAgent"
arch="all"
license="Apache-2.0"
depends="
	python3
	py3-setuptools
	py3-distro
	coreutils
	openssl
	openssh-server
	util-linux
	parted
	e2fsprogs
	shadow
	sudo
	bash
	sed
	grep
	iproute2
	iptables
	"
makedepends="
	py3-gpep517
	py3-wheel
	py3-distro
	"
subpackages="$pkgname-openrc"
source="$pkgname-$pkgver.tar.gz::https://github.com/Azure/WALinuxAgent/archive/refs/tags/v$pkgver.tar.gz
	waagent.initd
	"
builddir="$srcdir/WALinuxAgent-$pkgver"
options="!check !tracedeps"

build() {
	gpep517 build-wheel \
		--wheel-dir .dist \
		--output-fd 3 3>&1 >&2
}

package() {
	python3 -m installer -d "$pkgdir" \
		.dist/*.whl

	local sitedir=$(python3 -c "import site; print(site.getsitepackages()[0])")

	# Move waagent executable from site-packages/usr/sbin/ to /usr/sbin/
	install -Dm755 "$pkgdir/$sitedir/usr/sbin/waagent" \
		"$pkgdir/usr/sbin/waagent"

	# Install udev rules and logrotate config to their proper system paths
	install -Dm644 "$pkgdir/$sitedir/etc/udev/rules.d/"* \
		-t "$pkgdir/etc/udev/rules.d/"
	install -Dm644 "$pkgdir/$sitedir/etc/logrotate.d/waagent.logrotate" \
		"$pkgdir/etc/logrotate.d/waagent"

	# Clean up misplaced data_files directories inside site-packages
	rm -rf "$pkgdir/$sitedir/etc" "$pkgdir/$sitedir/usr"

	# Install default config and disable auto-update
	install -Dm644 "$builddir/config/waagent.conf" \
		"$pkgdir/etc/waagent.conf"
	sed -i 's/^AutoUpdate.Enabled=.*/AutoUpdate.Enabled=n/' \
		"$pkgdir/etc/waagent.conf"
	sed -i 's/^ResourceDisk.Format=.*/ResourceDisk.Format=n/' \
		"$pkgdir/etc/waagent.conf"
	sed -i 's/^ResourceDisk.EnableSwap=.*/ResourceDisk.EnableSwap=n/' \
		"$pkgdir/etc/waagent.conf"
	sed -i 's/^OS.EnableFirewall=.*/OS.EnableFirewall=n/' \
	    "$pkgdir/etc/waagent.conf"

	# Install OpenRC service script
	install -Dm755 "$srcdir/waagent.initd" \
		"$pkgdir/etc/init.d/waagent"
}

sha512sums=""
