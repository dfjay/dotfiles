# Remove once nixpkgs ships AeroSpace 0.22.2-Beta or newer.
_final: prev: {
  aerospace = prev.aerospace.overrideAttrs (previousAttrs: {
    version = "0.22.2-Beta";
    src = previousAttrs.src.overrideAttrs {
      outputHash = "sha256-PbgebZC5nGBblF8GXYKSwKXoHVmeGRRuc/ts4+gpLcE=";
    };
  });
}
