{ aspects, ... }:

{
  _module.args.postEditHook = import ../../lib/post-edit-hook.nix;

  flake.aspects.agents.includes = with aspects; [
    claude
    context7
    mcp
    engram
    pi
    skills
  ];
}
