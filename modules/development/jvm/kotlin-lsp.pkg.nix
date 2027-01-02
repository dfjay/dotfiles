{
  lib,
  stdenvNoCC,
  stdenv,
  fetchurl,
  makeBinaryWrapper,
  autoPatchelfHook,
  unzip,
  zlib,
}:

stdenvNoCC.mkDerivation (
  finalAttrs:
  let
    inherit (stdenvNoCC.hostPlatform) isLinux system;

    dist = "https://download.jetbrains.com/language-server/kotlin-server/${finalAttrs.version}/kotlin-server-${finalAttrs.version}";

    sources = {
      aarch64-darwin = {
        url = "${dist}-aarch64.sit";
        hash = "sha256-B104P7VAHefFfnFZnqFBuD4kLxz3MoBna/dCztUWnH4=";
      };
      x86_64-linux = {
        url = "${dist}.tar.gz";
        hash = "sha256-l/exUPLl+pnvaDn5qmwdKmapq8zgSxptW6E3n57l668=";
      };
    };
  in
  {
    pname = "kotlin-lsp";
    version = "271.4960.0";

    src = fetchurl sources.${system};

    nativeBuildInputs = [
      makeBinaryWrapper
    ]
    ++ (if isLinux then [ autoPatchelfHook ] else [ unzip ]);

    # The launcher and the bundled JBR are linked against FHS paths
    buildInputs = lib.optionals isLinux [
      stdenv.cc.cc.lib
      zlib
    ];

    # AWT and sound libraries of the JBR are never loaded by a headless server
    autoPatchelfIgnoreMissingDeps = isLinux;

    unpackPhase = if isLinux then "tar -xzf $src" else "unzip -q $src";
    sourceRoot = "kotlin-server-${finalAttrs.version}";

    # On darwin the bundle ships a signed JBR
    dontFixup = !isLinux;
    dontStrip = true;

    installPhase = ''
      mkdir -p $out/share
      cp -R . $out/share/kotlin-lsp
      makeWrapper $out/share/kotlin-lsp/bin/intellij-server $out/bin/kotlin-lsp
    '';

    meta = {
      mainProgram = "kotlin-lsp";
      platforms = builtins.attrNames sources;
    };
  }
)
