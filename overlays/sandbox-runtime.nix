final: prev: {
  sandbox-runtime = prev.sandbox-runtime.overrideAttrs (previousAttrs: {
    nativeBuildInputs = (previousAttrs.nativeBuildInputs or [ ]) ++ [
      final.buildPackages.bun
      final.buildPackages.jdk21_headless
    ];

    # The GitHub sources omit the JAR that the upstream npm release builds and ships.
    postBuild = (previousAttrs.postBuild or "") + ''
      npm run build:java-agent
    '';

    postInstall = (previousAttrs.postInstall or "") + ''
      test -s "$out/lib/node_modules/@anthropic-ai/sandbox-runtime/vendor/java-proxy-agent/srt-proxy-agent.jar"
    '';
  });
}
