{ lib
, stdenv
, fetchFromGitHub
, autoconf
, automake
, bison
, cmake
, coreutils
, flex
, gnutls
, libgcrypt
, libtool
, libuuid
, perl
, pkg-config
, python3
, texinfo
, zlib
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "proxysql";
  version = "2.7.4";

  src = fetchFromGitHub {
    owner = "sysown";
    repo = "proxysql";
    tag = "v${finalAttrs.version}";
    hash = "sha256-QhhEMvGDlESaifIpSdFnDTV0eGgsG0G7QgKZjUsEuqQ=";
  };

  patches = [
    ./makefiles.patch
    ./dont-phone-home.patch
    ./btree-cstdint.patch
  ];

  nativeBuildInputs = [
    autoconf
    automake
    bison
    cmake
    flex
    libtool
    perl
    pkg-config
    python3
    texinfo
  ];

  buildInputs = [
    gnutls
    libgcrypt
    libuuid
    zlib
  ];

  enableParallelBuilding = true;

  env = {
    GIT_VERSION = finalAttrs.version;
    CMAKE_POLICY_VERSION_MINIMUM = "3.5";
  };

  dontConfigure = true;

  # Unpack upstream's bundled dependency tarballs up front so patchShebangs
  # fixes /usr/bin/env and /bin/pwd references across every vendored build.
  preBuild = ''
    pushd deps
    for archive in \
      cityhash/cityhash-*.tar.gz \
      clickhouse-cpp/v2.3.0.tar.gz \
      coredumper/coredumper-*.tar.gz \
      curl/curl-*.tar.gz \
      libconfig/libconfig-*.tar.gz \
      libdaemon/libdaemon-*.tar.gz \
      libev/libev-*.tar.gz \
      libhttpserver/libhttpserver-*.tar.gz \
      libinjection/libinjection-*.tar.gz \
      libmicrohttpd/libmicrohttpd-*.tar.gz \
      libssl/openssl-*.tar.gz \
      lz4/lz4-*.tar.gz \
      mariadb-client-library/mariadb-connector-c-*.tar.gz \
      pcre/pcre-*.tar.gz \
      prometheus-cpp/prometheus-cpp-*.tar.gz \
      re2/re2-*.tar.gz \
      sqlite3/sqlite-amalgamation-*.tar.gz
    do
      tar -zxf "$archive" -C "$(dirname "$archive")"
    done
    tar --no-same-owner -jxf jemalloc/jemalloc-5.2.0.tar.bz2 -C jemalloc
    tar --strip-components=1 -zxf prometheus-cpp/civetweb-*.tar.gz -C prometheus-cpp/prometheus-cpp/3rdparty/civetweb

    # Apply libinjection's Python 3 shebang patch before patchShebangs rewrites line 1.
    patch -d libinjection/libinjection -p1 < libinjection/update-build-py3.diff

    # libstdc++ 16 no longer exposes internal std::__throw_bad_alloc from <new>.
    substituteInPlace jemalloc/jemalloc/src/jemalloc_cpp.cpp \
      --replace-fail "std::__throw_bad_alloc();" "throw std::bad_alloc();"

    substituteInPlace libhttpserver/libhttpserver/configure.ac \
      --replace-fail "/bin/pwd" "${coreutils}/bin/pwd"
    popd

    patchShebangs .
  '';

  preInstall = ''
    mkdir -p "$out"/{etc,bin,lib/systemd/system}
  '';

  postInstall = ''
    substituteInPlace "$out"/lib/systemd/system/proxysql.service \
      --replace-fail "/usr/bin/proxysql" "$out/bin/proxysql"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/proxysql" --version | grep -F "${finalAttrs.version}"
    runHook postInstallCheck
  '';

  meta = {
    description = "High-performance MySQL proxy (2.x series)";
    homepage = "https://proxysql.com/";
    license = lib.licenses.gpl3Only;
    mainProgram = "proxysql";
    platforms = lib.platforms.linux;
  };
})
