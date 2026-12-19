{lib}: goModule: {
  sourcePackage,
  interfaces,
  packageName,
  output,
}: let
  args = lib.escapeShellArgs [
    "-destination"
    output
    "-package"
    packageName
    sourcePackage
    (lib.concatStringsSep "," interfaces)
  ];
in
  goModule.overrideAttrs {
    doCheck = false;

    buildPhase = ''
      runHook preBuild
      go tool go.uber.org/mock/mockgen ${args}
      runHook postBuild
    '';

    installPhase = ''
      cp -- ${lib.escapeShellArg output} "$out"
    '';
  }
