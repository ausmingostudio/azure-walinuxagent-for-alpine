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
options="!check"

build() {
	gpep517 build-wheel \
		--wheel-dir .dist \
		--output-fd 3 3>&1 >&2
}

package() {
	python3 -m installer -d "$pkgdir" \
		.dist/*.whl

	install -Dm644 "$builddir/config/waagent.conf" \
		"$pkgdir/etc/waagent.conf"

	sed -i 's/^AutoUpdate.Enabled=.*/AutoUpdate.Enabled=n/' \
		"$pkgdir/etc/waagent.conf"

	install -Dm755 "$srcdir/waagent.initd" \
		"$pkgdir/etc/init.d/waagent"
}

sha512sums=""
