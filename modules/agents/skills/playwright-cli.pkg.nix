{
  runCommand,
  makeBinaryWrapper,
  playwright-driver,
  playwright-test,
}:

let
  browsers = playwright-driver.browsers.override {
    withFirefox = false;
    withWebkit = false;
  };
in
runCommand "playwright-cli-${playwright-test.version}"
  {
    nativeBuildInputs = [ makeBinaryWrapper ];
    passthru.skill = "${playwright-test}/lib/node_modules/playwright-core/lib/tools/skills/playwright-cli";
    meta.mainProgram = "playwright-cli";
  }
  ''
    makeWrapper ${playwright-test}/bin/playwright $out/bin/playwright-cli \
      --add-flags cli \
      --set-default PLAYWRIGHT_BROWSERS_PATH ${browsers} \
      --set-default PLAYWRIGHT_MCP_BROWSER chromium
  ''
