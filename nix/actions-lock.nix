{
  lib,
  pkgs,
  ...
}: {
  config.checks.actions-lock =
    pkgs.runCommand "actions-lock-check" {
      meta.description = "Check GitHub Actions lockfile";
      # The verifier expects a repository root even when .git is absent.
      GH_ACTIONS_LOCK_REPO_ROOT = lib.fileset.toSource {
        root = ../.;
        fileset = ../.github;
      };
    } ''
      cd "$GH_ACTIONS_LOCK_REPO_ROOT"
      ${lib.getExe pkgs.gh-actions-lock} --verify-local
      touch "$out"
    '';
}
