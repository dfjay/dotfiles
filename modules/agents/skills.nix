{ inputs, ... }:

{
  flake.aspects.skills.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      playwright-cli = pkgs.callPackage ./skills/playwright-cli.pkg.nix { };
      pocock = "${inputs.mattpocock-skills}/skills";

      trailofbitsSkills = lib.genAttrs [
        "modern-python"
        "property-based-testing"
        "second-opinion"
      ] (name: "${inputs.trailofbits-skills}/plugins/${name}/skills/${name}");

      gcxSkills = lib.genAttrs [
        "gcx"
        "debug-with-grafana"
        "investigate-alert"
        "manage-dashboards"
        "create-dashboard"
      ] (name: "${pkgs.gcx.src}/claude-plugin/skills/${name}");

      skills = {
        playwright-cli = playwright-cli.skill;
        use-modern-go = "${inputs.go-modern-guidelines}/plugin/skills/use-modern-go";
        grilling = "${pocock}/productivity/grilling";
        tdd = "${pocock}/engineering/tdd";
        diagnosing-bugs = "${pocock}/engineering/diagnosing-bugs";
      }
      // trailofbitsSkills
      // gcxSkills;

    in
    {
      programs.claude-code.skills = lib.mkIf config.programs.claude-code.enable skills;

      home.file = lib.mapAttrs' (
        name: source: lib.nameValuePair ".agents/skills/${name}" { inherit source; }
      ) skills;

      home.packages = [ playwright-cli ];
    };
}
