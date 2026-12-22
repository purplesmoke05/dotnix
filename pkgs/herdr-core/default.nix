{ lib
, stdenv
, fetchurl
, writableTmpDirAsHomeHook
}:

let
  version = "0.1.23";

  # Map Nix systems to release manifest assets. / Nix system を release manifest の asset に対応付ける。
  sources = {
    x86_64-linux = {
      asset = "herdr-core-linux-x86_64.tar.gz";
      hash = "sha256-wneaGD2NrlGD4Io0krf8sk6V1domOGQoNlqISpwCBm0=";
    };
    aarch64-linux = {
      asset = "herdr-core-linux-aarch64.tar.gz";
      hash = "sha256-fqLUo+0dW4uTMx9yZmqr9uIZ3HPBeRqEq0/0pu+TSD0=";
    };
    x86_64-darwin = {
      asset = "herdr-core-macos-x86_64.tar.gz";
      hash = "sha256-4PtWoe1iCb//CCrXg0TitYR/vjEi21XfNV1bu0wqjjM=";
    };
    aarch64-darwin = {
      asset = "herdr-core-macos-aarch64.tar.gz";
      hash = "sha256-QmJ8uTKNGBuAqqgvZOT0BP198S+fjHIyadcgjV6nbQk=";
    };
  };

  srcConfig = sources.${stdenv.hostPlatform.system}
    or (throw "Unsupported system: ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation (finalAttrs: {
  pname = "herdr-core";
  inherit version;

  src = fetchurl {
    url = "https://releases.herdr.dev/core/${finalAttrs.version}/${srcConfig.asset}";
    inherit (srcConfig) hash;
  };

  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 herdr-core "$out/bin/herdr-core"
    ln -s herdr-core "$out/bin/hc"
    install -Dm644 LICENSE "$out/share/licenses/herdr-core/LICENSE"
    install -Dm644 THIRD-PARTY-NOTICES "$out/share/licenses/herdr-core/THIRD-PARTY-NOTICES"
    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ writableTmpDirAsHomeHook ];
  installCheckPhase = ''
    runHook preInstallCheck
    HOME="$TMPDIR" "$out/bin/herdr-core" --version >/dev/null
    HOME="$TMPDIR" "$out/bin/hc" --version >/dev/null
    runHook postInstallCheck
  '';

  meta = {
    description = "Background terminal runtime for AI coding agents (hc)";
    homepage = "https://herdr.dev/core";
    changelog = "https://github.com/herdrdev/herdr-core/tags";
    license = lib.licenses.asl20;
    mainProgram = "hc";
    platforms = lib.attrNames sources;
  };
})
