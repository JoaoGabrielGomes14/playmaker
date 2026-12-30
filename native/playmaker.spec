Name: playmaker
Version: 2.7.2
Release: 1%{?dist}
Summary: Offline basketball play designer
License: LicenseRef-Proprietary
ExclusiveArch: x86_64
Prefix: /usr
Requires: gtk3, xdg-desktop-portal
# Cisco's build, from the fedora-cisco-openh264 repository Fedora enables by default.
Requires: openh264%{?_isa} >= 2.6
%global debug_package %{nil}
%global _binary_payload w6T2.zstdio
%global __provides_exclude_from ^%{_libdir}/playmaker/.*$
%global __requires_exclude ^lib(flutter_linux_gtk|app)\\.so.*$
%description
Design, animate and exchange coaching diagrams using a native Flutter application.
%install
install -d %{buildroot}%{_libdir}/playmaker %{buildroot}%{_bindir}
cp -a "%{project}/build/linux/x64/release/bundle/." %{buildroot}%{_libdir}/playmaker/
ln -s ../lib64/playmaker/playmaker %{buildroot}%{_bindir}/playmaker
install -Dm644 "%{project}/native/org.playmaker.desktop" %{buildroot}%{_datadir}/applications/org.playmaker.desktop
install -Dm644 "%{project}/native/playmaker.svg" %{buildroot}%{_datadir}/icons/hicolor/scalable/apps/org.playmaker.svg
install -Dm644 "%{project}/native/org.playmaker.xml" %{buildroot}%{_datadir}/mime/packages/org.playmaker.xml
%files
%{_libdir}/playmaker
%{_bindir}/playmaker
%{_datadir}/applications/org.playmaker.desktop
%{_datadir}/icons/hicolor/scalable/apps/org.playmaker.svg
%{_datadir}/mime/packages/org.playmaker.xml
%changelog
* Wed Dec 30 2026 Playmaker <playmaker@localhost> - 2.7.2-1
- Transition speed and Caption beside the slide count

* Wed Dec 30 2026 Playmaker <playmaker@localhost> - 2.7.1-1
- 3D close views fast again; draws with the powerful GPU

* Wed Dec 30 2026 Playmaker <playmaker@localhost> - 2.7.0-1
- Energy wall on screens and captions as options, better 3D motion, smaller install

* Wed Dec 30 2026 Playmaker <playmaker@localhost> - 2.6.1-1
- Windows installer; slide notes keep a margin in narrow windows

* Tue Dec 29 2026 Playmaker <playmaker@localhost> - 2.6.0-1
- Build ball handling by pressing the court, with one row of slides

* Tue Dec 29 2026 Playmaker <playmaker@localhost> - 2.4.0-1
- Add Ball Handling

* Mon Dec 28 2026 Playmaker <playmaker@localhost> - 2.3.0-1
- Initial native release
