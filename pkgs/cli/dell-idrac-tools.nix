{ autoPatchelfHook
, coreutils
, dmidecode
, fetchurl
, gnugrep
, kmod
, lib
, makeWrapper
, openssl
, rpmextract
, stdenv
, writeText
}:
let
  dchipmIni = writeText "dchipm.ini" ''
    hapi.openipmi.driverstarted=yes
    hapi.openipmi.issupportedversion=yes
    hapi.openipmi.basedriverprefix=ipmi_si
    hapi.openipmi.devicenodename=/dev/ipmi0
    hapi.openipmi.ispoweroffcapable=no
    hapi.allow.user.mode=no
  '';
in
stdenv.mkDerivation (finalAttrs: {
  pname = "dell-idrac-tools";
  version = "11.4.2.0-1990";

  src = fetchurl {
    url = "https://dl.dell.com/FOLDER14927789M/1/Dell-iDRACTools-Web-LX-${finalAttrs.version}_A00.tar.gz";
    # Dell's Akamai CDN rejects default curl user agents with HTTP 403.
    curlOptsList = [ "-A" "Mozilla" ];
    hash = "sha256-F+8iTVy0tka4fbtL/z9PWvkBvH41ifDycULKoLShMLA=";
  };

  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    rpmextract
  ];

  buildInputs = [
    stdenv.cc.cc.lib
  ];

  # idracadm7 dlopen()s libssl.so for remote HTTPS sessions and libdchipm.so.11
  # for local IPMI/HAPI access.
  runtimeDependencies = [
    (lib.getLib openssl)
  ];

  appendRunpaths = [
    "${placeholder "out"}/opt/dell/srvadmin/lib64"
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p rpm-root
    (
      cd rpm-root
      rpmextract ../iDRACTools/racadm/RHEL10/x86_64/srvadmin-argtable2-${finalAttrs.version}.el10.x86_64.rpm
      rpmextract ../iDRACTools/racadm/RHEL10/x86_64/srvadmin-hapi-${finalAttrs.version}.el10.x86_64.rpm
      rpmextract ../iDRACTools/racadm/RHEL10/x86_64/srvadmin-idracadm7-${finalAttrs.version}.el10.x86_64.rpm
    )

    mkdir -p "$out/bin" "$out/opt/dell/srvadmin" "$out/share/dell-idrac-tools" "$out/share/doc/dell-idrac-tools"
    cp -a rpm-root/opt/dell/srvadmin/{bin,etc,lib64,sbin} "$out/opt/dell/srvadmin/"

    # The RPM ships an empty dchipm.ini; populate both <inipath>/ini/ and
    # <installpath>/ini/ so local OpenIPMI access works out of the store.
    install -Dm444 ${dchipmIni} "$out/opt/dell/srvadmin/etc/srvadmin-hapi/ini/dchipm.ini"
    install -Dm444 ${dchipmIni} "$out/opt/dell/srvadmin/ini/dchipm.ini"

    cat "$out"/opt/dell/srvadmin/etc/omreg.d/*.cfg > "$out/share/dell-idrac-tools/omreg.cfg"
    substituteInPlace "$out/share/dell-idrac-tools/omreg.cfg" \
      --replace-fail "hapi.logpath=/opt/dell/srvadmin/var/log/openmanage" "hapi.logpath=/var/log" \
      --replace-fail "hapi.vardatapath=/opt/dell/srvadmin/var/lib/openmanage" "hapi.vardatapath=/var/lib/srvadmin-hapi" \
      --replace-fail "/opt/dell/srvadmin" "$out/opt/dell/srvadmin"
    ln -s ../../../../share/dell-idrac-tools/omreg.cfg "$out/opt/dell/srvadmin/etc/omreg.cfg"

    substituteInPlace "$out/opt/dell/srvadmin/sbin/racadm-wrapper-idrac7" \
      --replace-fail "/opt/dell/srvadmin/bin/idracadm7" "$out/opt/dell/srvadmin/bin/idracadm7"

    chmod +x "$out/opt/dell/srvadmin/sbin/racadm-wrapper-idrac7"
    ln -s racadm-wrapper-idrac7 "$out/opt/dell/srvadmin/sbin/racadm"
    ln -s ../opt/dell/srvadmin/bin/idracadm7 "$out/bin/idracadm7"
    ln -s ../opt/dell/srvadmin/bin/idracadm7 "$out/bin/racadm"

    cat > "$out/bin/dell-idrac-tools-setup" <<'EOF'
    #!/bin/sh
    set -eu

    # Idempotent. Creates the out-of-store state local racadm needs.
    [ "$(${lib.getExe' coreutils "id"} -u)" = 0 ] || exit 0
    if [ ! -e /dev/ipmi0 ]; then
      PATH="''${PATH:+''${PATH}:}${lib.makeBinPath [ kmod ]}" modprobe -a ipmi_devintf ipmi_si 2>/dev/null || true
    fi
    if [ ! -d /var/lib/srvadmin-hapi/.ipc ]; then
      ${lib.getExe' coreutils "mkdir"} -p /var/lib/srvadmin-hapi/.ipc
    fi
    omreg="${placeholder "out"}/share/dell-idrac-tools/omreg.cfg"
    if [ "$(${lib.getExe' coreutils "readlink"} /opt/dell/srvadmin/etc/omreg.cfg 2>/dev/null || true)" != "$omreg" ]; then
      ${lib.getExe' coreutils "mkdir"} -p /opt/dell/srvadmin/etc
      ${lib.getExe' coreutils "ln"} -sfn "$omreg" /opt/dell/srvadmin/etc/omreg.cfg
    fi
    EOF
    chmod +x "$out/bin/dell-idrac-tools-setup"

    install -Dm644 COPYRIGHT.txt "$out/share/doc/dell-idrac-tools/COPYRIGHT.txt"
    install -Dm644 license.txt "$out/share/doc/dell-idrac-tools/license.txt"
    install -Dm644 iDRACTools/readme.txt "$out/share/doc/dell-idrac-tools/readme.txt"

    runHook postInstall
  '';

  postFixup = ''
    wrapProgram "$out/opt/dell/srvadmin/bin/idracadm7" \
      --prefix PATH : ${lib.makeBinPath [ dmidecode gnugrep ]} \
      --run "$out/bin/dell-idrac-tools-setup"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    sh -n "$out/bin/dell-idrac-tools-setup"
    "$out/bin/dell-idrac-tools-setup"
    grep -Fq "hapi.openipmi.driverstarted=yes" "$out/opt/dell/srvadmin/ini/dchipm.ini"
    grep -Fq "hapi.openipmi.driverstarted=yes" "$out/opt/dell/srvadmin/etc/srvadmin-hapi/ini/dchipm.ini"
    grep -Fq "hapi.installpath=$out/opt/dell/srvadmin" "$out/share/dell-idrac-tools/omreg.cfg"
    grep -Fq "hapi.vardatapath=/var/lib/srvadmin-hapi" "$out/share/dell-idrac-tools/omreg.cfg"
    grep -Fq "hapi.logpath=/var/log" "$out/share/dell-idrac-tools/omreg.cfg"
    test -L "$out/opt/dell/srvadmin/etc/omreg.cfg"
    test -e "$out/opt/dell/srvadmin/etc/omreg.cfg"
    "$out/bin/racadm" version | grep -Fq "RACADM version 11.4.2.0"
    "$out/bin/idracadm7" version | grep -Fq "RACADM version 11.4.2.0"
    "$out/opt/dell/srvadmin/sbin/racadm" version | grep -Fq "RACADM version 11.4.2.0"
    "$out/bin/racadm" | grep -Fq "RACADM usage syntax"

    runHook postInstallCheck
  '';

  meta = {
    description = "Dell iDRAC Tools (RACADM) CLI for managing Dell PowerEdge iDRAC controllers";
    homepage = "https://www.dell.com/idracmanuals";
    license = lib.licenses.unfree;
    mainProgram = "racadm";
    maintainers = [ lib.maintainers.jpetrucciani ];
    platforms = [ "x86_64-linux" ];
  };
})
