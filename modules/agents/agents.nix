{ aspects, ... }:

{
  flake.aspects.agents.includes = with aspects; [
    claude
    mcp
    engram
    pi
    skills
  ];
}
