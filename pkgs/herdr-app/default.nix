{ lib
, stdenv
, fetchurl
, autoPatchelfHook
, makeWrapper
, copyDesktopItems
, makeDesktopItem
, writableTmpDirAsHomeHook
, herdr-core
, libglvnd
, libxcb
, libxkbcommon
, vulkan-loader
, wayland
}:

let
  version = "0.1.21";

  # Map Linux Nix systems to release manifest assets. / Linux の Nix system を release manifest の asset に対応付ける。
  sources = {
    x86_64-linux = {
      asset = "herdr-app-linux-x86_64.tar.gz";
      hash = "sha256-vNUFWyMJJozdnn+ktt36Pjq8XG/7Ez3L5hzqRKSlHTU=";
    };
    aarch64-linux = {
      asset = "herdr-app-linux-aarch64.tar.gz";
      hash = "sha256-z19gdynL0qZxQs7q37CAbO8HxzZ+TofcOADlPvuLv6I=";
    };
  };

  srcConfig = sources.${stdenv.hostPlatform.system}
    or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  # Libraries dlopened by GPUI on Linux (libxcb and libxkbcommon are already on RUNPATH via NEEDED). Kept on DT_RUNPATH instead of LD_LIBRARY_PATH so terminal child processes stay clean. / Linux の GPUI が dlopen するライブラリ群（libxcb と libxkbcommon は NEEDED 経由で RUNPATH に入る）。端末配下の子プロセスへ波及させないよう LD_LIBRARY_PATH ではなく DT_RUNPATH に載せる。
  runtimeLibs = [
    vulkan-loader
    wayland
    libglvnd
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "herdr-app";
  inherit version;

  src = fetchurl {
    url = "https://releases.herdr.dev/app/${finalAttrs.version}/${srcConfig.asset}";
    inherit (srcConfig) hash;
  };

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    makeWrapper
  ];

  buildInputs = [
    libxcb
    libxkbcommon
    stdenv.cc.cc.lib
  ];

  appendRunpaths = [
    (lib.makeLibraryPath runtimeLibs)
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "herdr-app";
      desktopName = "Herdr";
      comment = "Terminals and coding agents that keep running";
      exec = "herdr-app";
      icon = "herdr-app";
      categories = [ "Development" ];
      startupWMClass = "herdr-app";
      terminal = false;
    })
  ];

  installPhase = ''
    runHook preInstall
    # Keep herdr-app.svg out of the binary directory so update.rs skips self-updating into the read-only Nix store. / 読み取り専用の Nix store へ自己更新を試みないよう、herdr-app.svg はバイナリと同階層に置かない。
    install -Dm755 herdr-app "$out/libexec/herdr-app"
    install -Dm644 herdr-app.svg "$out/share/icons/hicolor/scalable/apps/herdr-app.svg"
    install -Dm644 LICENSE "$out/share/licenses/herdr-app/LICENSE"
    install -Dm644 THIRD-PARTY-NOTICES "$out/share/licenses/herdr-app/THIRD-PARTY-NOTICES"

    mkdir -p "$out/bin"
    makeWrapper "$out/libexec/herdr-app" "$out/bin/herdr-app" \
      --set HERDR_TELEMETRY 0 \
      --suffix PATH : ${lib.makeBinPath [ herdr-core ]}
    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ writableTmpDirAsHomeHook ];
  installCheckPhase = ''
    runHook preInstallCheck
    HOME="$TMPDIR" "$out/bin/herdr-app" --version >/dev/null
    runHook postInstallCheck
  '';

  meta = {
    description = "Native GPUI desktop app for terminals and AI coding agents";
    homepage = "https://herdr.dev";
    changelog = "https://github.com/herdrdev/herdr-app/tags";
    license = lib.licenses.asl20;
    mainProgram = "herdr-app";
    platforms = lib.attrNames sources;
  };
})
