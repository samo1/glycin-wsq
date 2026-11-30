Name:           glycin-wsq
Version:        0.1.0
Release:        1%{?dist}
Summary:        Glycin loader for WSQ fingerprint images

# glycin-wsq itself is MIT. Statically linked, vendored Rust crates:
# MIT
# MIT OR Apache-2.0
# Unlicense OR MIT
# MPL-2.0 OR LGPL-2.1-or-later
# MIT OR Apache-2.0 OR LGPL-2.1-or-later
# Apache-2.0 WITH LLVM-exception OR Apache-2.0 OR MIT
# BSD-2-Clause OR Apache-2.0 OR MIT
# (MIT OR Apache-2.0) AND Unicode-3.0
License:        MIT AND (MIT OR Apache-2.0) AND (Unlicense OR MIT) AND (MPL-2.0 OR LGPL-2.1-or-later) AND (MIT OR Apache-2.0 OR LGPL-2.1-or-later) AND (Apache-2.0 WITH LLVM-exception OR Apache-2.0 OR MIT) AND (BSD-2-Clause OR Apache-2.0 OR MIT) AND Unicode-3.0
URL:            https://github.com/samo1/glycin-wsq
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz
# Created with scripts/make-vendor-tarball.sh; attached to the GitHub release.
Source1:        %{url}/releases/download/v%{version}/%{name}-%{version}-vendor.tar.xz

ExclusiveArch:  %{rust_arches}

BuildRequires:  cargo-rpm-macros >= 26
BuildRequires:  libseccomp-devel
BuildRequires:  desktop-file-utils

# Built against glycin-utils 4.1.0, which speaks the loader protocol of glycin 2.1.x.
# glycin-loaders also owns the loader and config directories we install into.
Requires:       (glycin-loaders >= 2.1 with glycin-loaders < 2.2)
Requires:       shared-mime-info

%global loaderdir glycin-loaders/2+

%description
Adds support for WSQ (Wavelet Scalar Quantization) fingerprint images to glycin,
GNOME's sandboxed image loading library. With it, GNOME Image Viewer (Loupe) and
other glycin-based applications can open .wsq files. Also registers the
image/x-wsq MIME type and lets file managers open WSQ files with Loupe.

%prep
%autosetup -n %{name}-%{version} -p1 -a1
%cargo_prep -v vendor

%build
%cargo_build
%{cargo_license_summary}
%{cargo_license} > LICENSE.dependencies
%{cargo_vendor_manifest}

%install
install -Dpm 0755 target/rpm/%{name} %{buildroot}%{_libexecdir}/%{loaderdir}/%{name}
install -dm 0755 %{buildroot}%{_datadir}/%{loaderdir}/conf.d
sed 's|@EXEC@|%{_libexecdir}/%{loaderdir}/%{name}|' data/%{name}.conf.in \
    > %{buildroot}%{_datadir}/%{loaderdir}/conf.d/%{name}.conf
install -Dpm 0644 data/image-x-wsq.xml %{buildroot}%{_datadir}/mime/packages/%{name}.xml
# Hidden helper entry so file managers open WSQ files with Loupe.
install -Dpm 0644 data/%{name}-loupe.desktop %{buildroot}%{_datadir}/applications/%{name}-loupe.desktop

%check
desktop-file-validate %{buildroot}%{_datadir}/applications/%{name}-loupe.desktop
%cargo_test

%files
%license LICENSE LICENSE.dependencies cargo-vendor.txt
%doc README.md
%{_libexecdir}/%{loaderdir}/%{name}
%{_datadir}/%{loaderdir}/conf.d/%{name}.conf
%{_datadir}/mime/packages/%{name}.xml
%{_datadir}/applications/%{name}-loupe.desktop

%changelog
* Mon Nov 30 2026 Samuel Valis <samuel.valis@meluzina.sk> - 0.1.0-1
- Initial package
