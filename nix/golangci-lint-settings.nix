{
  issues = {
    # Print all issues reported by all linters.
    max-issues-per-linter = 0;
    max-same-issues = 0;
  };

  linters = {
    enable = ["nolintlint" "revive"];

    settings = {
      errcheck.exclude-functions = ["fmt.Fprint" "fmt.Fprintf" "fmt.Fprintln"];
      govet.enable = ["nilness" "reflectvaluecompare" "sortslice" "unusedwrite"];
    };

    exclusions = {
      generated = "lax";
      rules = [
        # Keep descriptive parameter names even when an implementation leaves them unused.
        {
          linters = ["revive"];
          text = ''unused-parameter: parameter \S+ seems to be unused, consider removing or renaming it as _'';
        }
      ];
    };
  };

  formatters = {
    enable = ["gofumpt"];
    exclusions.generated = "lax";
  };
}
