# Remove once nixpkgs ships AeroSpace 0.23.0-Beta or newer.
_final: prev: {
  aerospace = prev.aerospace.overrideAttrs (previousAttrs: {
    version = "0.23.0-Beta";
    src = previousAttrs.src.overrideAttrs {
      outputHash = "sha256-4qrUipy0/Macwv6Pz3ByNPpT2m/kpl2kCj+QzeBvA44=";
    };
  });
}
