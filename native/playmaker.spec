# native/fedora.sh passes the version. A beta is a separate package that
# installs next to the normal one and shares no file with it.
%if 0%{?beta}
%global app playmaker-beta
%global id org.playmaker.beta
%else
%global app playmaker
%global id org.playmaker
%endif
Name: %{app}
Version: %{appversion}
Release: 1%{?dist}
Summary: Offline basketball play designer
License: LicenseRef-Proprietary
ExclusiveArch: x86_64
Prefix: /usr
Requires: gtk3, xdg-desktop-portal
# Cisco's build, from the fedora-cisco-openh264 repository Fedora enables by default.
Requires: openh264%{?_isa} >= 2.6
# Reads the videos a coach puts next to a move. Part of every Fedora desktop.
Requires: gstreamer1-plugins-base%{?_isa}, gstreamer1-plugins-good%{?_isa}
Recommends: gstreamer1-plugin-openh264%{?_isa}
%global debug_package %{nil}
%global _binary_payload w6T2.zstdio
%global __provides_exclude_from ^%{_libdir}/%{app}/.*$
%global __requires_exclude ^lib(flutter_linux_gtk|app)\\.so.*$
%description
Design, animate and exchange coaching diagrams using a native Flutter application.
%install
install -d %{buildroot}%{_libdir}/%{app} %{buildroot}%{_bindir}
cp -a "%{project}/build/linux/x64/release/bundle/." %{buildroot}%{_libdir}/%{app}/
ln -s ../lib64/%{app}/playmaker %{buildroot}%{_bindir}/%{app}
install -Dm644 "%{project}/native/%{id}.desktop" %{buildroot}%{_datadir}/applications/%{id}.desktop
install -Dm644 "%{project}/native/%{app}.svg" %{buildroot}%{_datadir}/icons/hicolor/scalable/apps/%{id}.svg
%if ! 0%{?beta}
install -Dm644 "%{project}/native/org.playmaker.xml" %{buildroot}%{_datadir}/mime/packages/org.playmaker.xml
%endif
%files
%{_libdir}/%{app}
%{_bindir}/%{app}
%{_datadir}/applications/%{id}.desktop
%{_datadir}/icons/hicolor/scalable/apps/%{id}.svg
%if ! 0%{?beta}
%{_datadir}/mime/packages/org.playmaker.xml
%endif
%changelog
* Sat Jan 02 2027 Playmaker <playmaker@localhost> - 4.1.0-1
- Out of beta: practices, teams, options, automatic defense, presenting, printing, player mode and sharing by QR code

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
