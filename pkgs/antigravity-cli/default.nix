{ lib
, stdenvNoCC
, fetchurl
, autoPatchelfHook
, versionCheckHook
}:

let
  version = "1.6.2";

  # Release URLs and sha512 hashes from Google's manifest (https://storage.googleapis.com/antigravity-public/antigravity-cli/<version>/manifest.json). / 配布 URL と sha512 ハッシュは Google のリリースマニフェストから取得。
  sources = {
    x86_64-linux = {
      url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.2-6330288968695808/linux-x64/cli_linux_x64.tar.gz";
      hash = "sha512-OqSeEl4zzD0QrhU07cRNAgOMoRb+ubzpfzuD0eTlgJv6t9XldwxiWvGvd9VXGtzDmeYSHEtygXrask4n6/fa4g==";
    };
    aarch64-linux = {
      url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.2-6330288968695808/linux-arm/cli_linux_arm64.tar.gz";
      hash = "sha512-4RENsl890q2hXe2+idDNf8t2BtWAALAsYWZpkwcsSFOCVkugWdL0iKzvlNJziEDBwfmMv2rf3i6+CJC7ehf8hA==";
    };
    aarch64-darwin = {
      url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.2-6330288968695808/darwin-arm/cli_mac_arm64.tar.gz";
      hash = "sha512-KcN9LigJ7qDulvrrV3Pj+/WuUrRK9m82/HiNFFBv4e89ySGaFa/V9y/FT59+f8KDXySyPALw9cIIZkwfKKzTAA==";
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
