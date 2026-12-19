{
  fetchurl,
  stdenvNoCC,
}: let
  version = "0.9.0";
  assets = import ./assets.nix;
  asset = assets.${stdenvNoCC.hostPlatform.system};
in
  stdenvNoCC.mkDerivation {
    pname = "stitchmd";
    inherit version;
    meta.mainProgram = "stitchmd";
    dontBuild = true;
    # The release archive puts the binary at the archive root.
    sourceRoot = ".";

    src = fetchurl {
      hash = asset.hash;
      url = "https://github.com/abhinav/stitchmd/releases/download/v${version}/${asset.archive}";
    };

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin
      cp stitchmd $out/bin/stitchmd

      runHook postInstall
    '';

    checkPhase = ''
      runHook preCheck

      $out/bin/stitchmd --version

      runHook postCheck
    '';
  }
