{ autoPatchelfHook
, fetchurl
, lib
, openssl
, rpmextract
, stdenv
}:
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

    mkdir -p "$out/bin" "$out/opt/dell/srvadmin" "$out/share/doc/dell-idrac-tools"
    cp -a rpm-root/opt/dell/srvadmin/{bin,etc,lib64,sbin} "$out/opt/dell/srvadmin/"

    cat "$out"/opt/dell/srvadmin/etc/omreg.d/*.cfg > "$out/opt/dell/srvadmin/etc/omreg.cfg"
    substituteInPlace "$out/opt/dell/srvadmin/etc/omreg.cfg" \
      --replace-fail "/opt/dell/srvadmin" "$out/opt/dell/srvadmin"
    substituteInPlace "$out/opt/dell/srvadmin/sbin/racadm-wrapper-idrac7" \
      --replace-fail "/opt/dell/srvadmin/bin/idracadm7" "$out/opt/dell/srvadmin/bin/idracadm7"

    chmod +x "$out/opt/dell/srvadmin/sbin/racadm-wrapper-idrac7"
    ln -s racadm-wrapper-idrac7 "$out/opt/dell/srvadmin/sbin/racadm"
    ln -s ../opt/dell/srvadmin/bin/idracadm7 "$out/bin/idracadm7"
    ln -s ../opt/dell/srvadmin/bin/idracadm7 "$out/bin/racadm"

    install -Dm644 COPYRIGHT.txt "$out/share/doc/dell-idrac-tools/COPYRIGHT.txt"
    install -Dm644 license.txt "$out/share/doc/dell-idrac-tools/license.txt"
    install -Dm644 iDRACTools/readme.txt "$out/share/doc/dell-idrac-tools/readme.txt"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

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
