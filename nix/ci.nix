{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) mkOption types;
  cfg = config.ci;
  workflowPath = ".github/workflows/ci.yml";
  committedWorkflow = ../. + "/${workflowPath}";

  workflow = (pkgs.formats.yaml {}).generate "ci.yml" {
    name = "CI";
    on = {
      push.branches = ["main"];
      pull_request.branches = ["*"];
      workflow_dispatch = {};
    };
    permissions.contents = "read";
    inherit jobs;
  };

  jobs = {
    checks = {
      name = "Checks";
      runs-on = "ubuntu-latest";
      steps = setupSteps ++ map checkStep cfg.checks ++ [tidyStep];
    };

    unit = {
      name = description cfg.unit.check;
      runs-on = "ubuntu-latest";
      steps =
        setupSteps
        ++ coverageSteps {
          inherit (cfg.unit) check coverageFile;
          name = description cfg.unit.check;
        };
    };

    integration = let
      name = "Integration test / tmux \${{ matrix.tmux }}";
    in {
      inherit name;
      runs-on = "ubuntu-latest";
      strategy = {
        fail-fast = false;
        matrix.include =
          map (version: {
            tmux = version;
            check = "integration-${builtins.replaceStrings ["."] ["_"] version}";
          })
          cfg.integration.versions;
      };
      steps =
        setupSteps
        ++ coverageSteps {
          inherit name;
          inherit (cfg.integration) coverageFile;
          check = "\${{ matrix.check }}";
        };
    };
  };

  description = check: config.checks.${check}.meta.description or check;

  checkStep = check: {
    name = description check;
    run = buildCheck check;
  };

  buildCheck = check: "nix build -L --no-link ${lib.escapeShellArg ".#checks.x86_64-linux.${check}"}";

  tidyStep = {
    name = "Check Go module dependencies";
    run = ''
      nix develop -c bash -ec '
        go mod tidy -diff
        go -C integration mod tidy -diff
      '
    '';
  };

  coverageSteps = {
    name,
    check,
    coverageFile,
  }: [
    {
      inherit name;
      id = "build";
      run = ''
        out=$(${buildCheck check} --print-out-paths)
        printf 'out=%s\n' "$out" >> "$GITHUB_OUTPUT"
      '';
    }
    (uploadCoverage coverageFile)
  ];

  uploadCoverage = file: {
    name = "Upload coverage";
    uses = "codecov/codecov-action@v7.0.0";
    "with" = {
      files = "\${{ steps.build.outputs.out }}/${file}";
      disable_search = true;
      token = "\${{ secrets.CODECOV_TOKEN }}";
    };
  };

  setupSteps = [
    {
      name = "Check out repository";
      uses = "actions/checkout@v6.1.0";
    }
    {
      name = "Install Nix";
      uses = "DeterminateSystems/determinate-nix-action@v3.25.0";
    }
    {
      name = "Cache Nix builds";
      uses = "DeterminateSystems/magic-nix-cache-action@v15";
      "with" = {
        use-gha-cache = "enabled";
        use-flakehub = "disabled";
      };
    }
  ];

  updateCI = pkgs.writeShellApplication {
    name = "update-ci";
    runtimeInputs = [pkgs.coreutils];
    text = ''
      install -m 0644 "${workflow}" "${workflowPath}"
    '';
  };
in {
  options.ci = {
    checks = mkOption {
      type = types.listOf types.str;
      description = "Flake checks to run as steps in the shared CI job, in order.";
    };
    unit = {
      check = mkOption {
        type = types.str;
        description = "Flake check to run in the unit test job.";
      };
      coverageFile = mkOption {
        type = types.str;
        description = "Coverage file relative to the unit check output.";
      };
    };
    integration = {
      versions = mkOption {
        type = types.nonEmptyListOf types.str;
        description = "tmux versions to run in the integration matrix.";
      };
      coverageFile = mkOption {
        type = types.str;
        description = "Coverage file relative to each integration check output.";
      };
    };
  };

  config.checks.ci-workflow =
    pkgs.runCommand "ci-workflow-check" {
      meta.description = "Check generated CI workflow";
      nativeBuildInputs = [pkgs.diffutils];
    } ''
      if ! diff -u --label "${workflowPath}" --label "${workflowPath} (expected)" \
        "${committedWorkflow}" "${workflow}"; then
        echo "Run nix run .#update-ci from the checkout root."
        exit 1
      fi
      touch "$out"
    '';

  config.apps.update-ci = {
    type = "app";
    program = lib.getExe updateCI;
  };
}
