{ lib
, stdenvNoCC
, fetchurl
, autoPatchelfHook
, versionCheckHook
}:

let
  version = "1.5.19";

  # Release URLs and sha512 hashes from Google's manifest (https://storage.googleapis.com/antigravity-public/antigravity-cli/<version>/manifest.json). / 配布 URL と sha512 ハッシュは Google のリリースマニフェストから取得。
  sources = {
    x86_64-linux = {
      url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.19-6272854199762944/linux-x64/cli_linux_x64.tar.gz";
      hash = "sha512-oATwztf/Ej/B3+l0DpS2h/H+PWzc9oZEbSaBeRyZB8iv4uDQ3eICKdZexctba0zahHeulCBe08AhJXOECQiOCA==";
    };
    aarch64-linux = {
      url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.19-6272854199762944/linux-arm/cli_linux_arm64.tar.gz";
      hash = "sha512-oCtrC2tj9ULBma5qklLZFrn8MT4vduCayqcv+twrnMgJfZ7adMqq6YMEqQ+ib6FjG+jYrKLWkTgnUsgzY55kNQ==";
    };
    aarch64-darwin = {
      url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.19-6272854199762944/darwin-arm/cli_mac_arm64.tar.gz";
      hash = "sha512-oh2y5bdyT9HPMbhcB8zVwuoe+HKJgPR0BB40U7n0FcwZBH8SvTWyi3MPBeGDxNAPvEB+OVeGd9UXbkny5soSuw==";
    };
  };

  srcConfig = sources.${stdenvNoCC.hostPlatform.system}
    or (throw "antigravity-cli: unsupported system ${stdenvNoCC.hostPlatform.system}");
in
stdenvNoCC.mkDerivation {
  pname = "antigravity-cli";
  inherit version;

  strictDeps = true;
  __structuredAttrs = true;

  src = fetchurl {
    inherit (srcConfig) url hash;
  };

  sourceRoot = ".";

  nativeBuildInputs = lib.optionals stdenvNoCC.hostPlatform.isElf [ autoPatchelfHook ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 antigravity $out/bin/agy

    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru.updateScript = ./update.sh;

  meta = {
    description = "Google's Go-based terminal user interface (TUI) agent client";
    homepage = "https://antigravity.google";
    changelog = "https://antigravity.google/changelog";
    license = lib.licenses.unfree;
    platforms = lib.attrNames sources;
    mainProgram = "agy";
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
