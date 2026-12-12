{ aspects, ... }:

{
  flake.aspects.development.includes = with aspects; [
    beam
    docker
    formats
    go
    js
    just
    jvm
    k8s
    lazydocker
    nix
    postgres
    python
    rust
  ];
}
