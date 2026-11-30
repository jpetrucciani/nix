# This overlay provides some overrides/fixes for various packages
final: prev:
let
  inherit (final.stdenv.hostPlatform) isDarwin;
  cudaDriverRunpath = pkg: pkg.overrideAttrs (old: {
    # Header sorting corrupts these executables; a second RPATH rewrite aborts.
    patchelfFlags = (old.patchelfFlags or [ ]) ++ [ "--no-sort" ];
    dontUseAutoAddDriverRunpath = true;
    appendRunpaths = (old.appendRunpaths or [ ]) ++ [ "${final.addDriverRunpath.driverLink}/lib" ];
  });
in
{
  # fix for getting yank working on darwin
  yank = prev.yank.overrideAttrs (attrs: {
    makeFlags = if isDarwin then [ "YANKCMD=/usr/bin/pbcopy" ] else attrs.makeFlags;
  });

  sssd = prev.sssd.override { python3 = final.python311; };

  cudaPackages = prev.cudaPackages.overrideScope (_final: _prev: {
    cuda_gdb = cudaDriverRunpath _prev.cuda_gdb;
    cuda_sanitizer_api = cudaDriverRunpath _prev.cuda_sanitizer_api;
  });
}
