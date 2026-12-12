# The unit test check writes its coverage profile to $out/cover.out.
{
  config,
  lib,
  ...
}: let
  inherit (config.unit) goModule race;

  raceFlag =
    if race
    then "-race"
    else "";
in {
  options.unit = {
    goModule = lib.mkOption {
      type = lib.types.package;
      description = "The buildGoModule derivation whose unit tests supply coverage.";
    };

    race = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the race detector during unit tests.";
    };
  };

  config.checks.unit = goModule.overrideAttrs (old: {
    meta = (old.meta or {}) // {description = "Unit test";};
    doCheck = true;
    env =
      old.env
      // (
        if race
        then {CGO_ENABLED = "1";}
        else {}
      );

    # Run go test once so all packages contribute to the same coverage profile.
    # The standard check phase runs each package separately.
    checkPhase = ''
      runHook preCheck
      go test ${raceFlag} -coverpkg=./... -coverprofile=cover.out ./...
      runHook postCheck
    '';

    postInstall = ''
      ${old.postInstall or ""}
      cp cover.out "$out/cover.out"
    '';
  });
}
