{ lib
, stdenv
, bun
, darwin
, fetchFromGitHub
, makeWrapper
, models-dev
, nodejs
, ripgrep
, sysctl
, installShellFiles
, versionCheckHook
, wayland
, writableTmpDirAsHomeHook
,
}:
let
  node_modules =
    finalAttrs:
    stdenv.mkDerivation {
      pname = "${finalAttrs.pname}-node_modules";
      inherit (finalAttrs) version src;

      __structuredAttrs = true;
      strictDeps = true;

      impureEnvVars = lib.fetchers.proxyImpureEnvVars ++ [
        "GIT_PROXY_COMMAND"
        "SOCKS_SERVER"
      ];

      nativeBuildInputs = [
        bun
        writableTmpDirAsHomeHook
      ];

      dontConfigure = true;

      buildPhase = ''
        runHook preBuild

        export BUN_INSTALL_CACHE_DIR=$(mktemp -d)
        bun install \
          --cpu="*" \
          --frozen-lockfile \
          --filter ./ \
          --filter ./packages/app \
          --filter ./packages/desktop \
          --filter ./packages/cli \
          --ignore-scripts \
          --no-progress \
          --os="*"

        bun --bun ./nix/scripts/canonicalize-node-modules.ts
        bun --bun ./nix/scripts/normalize-bun-binaries.ts

        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall

        mkdir -p $out
        find . -type d -name node_modules -exec cp -R --parents {} $out \;

        # opencode targets only Linux and Darwin (see meta.platforms), so the
        # Windows executables that "bun install --os=*" fetches are never
        # executed. Dropping them keeps the output reproducible on hosts whose
        # security endpoint agents scan the store, and removes the vulnerable
        # bundled 7za.exe that will be quarantined.
        find $out -type f -name '*.exe' -delete

        runHook postInstall
      '';

      # NOTE: Required else we get errors that our fixed-output derivation references store paths
      dontFixup = true;

      # The fetched tree differs between Linux and Darwin. / 取得されるツリーは Linux と Darwin で異なる。
      outputHash =
        if stdenv.hostPlatform.isDarwin
        then "sha256-vABaoti3uxtA/mLr4G02RnFfWiSbdDRtzdPPnvTA7FI="
        else "sha256-fHHiEJEA9dMuxzTCOZ7NLkZB9eQesHupfhShyvEceVo=";
      outputHashAlgo = "sha256";
      outputHashMode = "recursive";
    };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "opencode";
  version = "2.6.7";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "anomalyco";
    repo = "opencode";
    tag = "v${finalAttrs.version}";
    hash = "sha256-pkiPyOek0zTL6rzXarDC2mvJOozJckXx/H6IpHxELoc=";
  };

  # Bun code splitting can break compiled prompts. / Bun のコード分割でプロンプト実行が壊れることがある。
  postPatch = ''
    substituteInPlace packages/cli/script/build.ts \
      --replace-fail 'splitting: true' 'splitting: false'
  '';

  nativeBuildInputs = [
    bun
    nodejs
    installShellFiles
    makeWrapper
    writableTmpDirAsHomeHook
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    darwin.sigtool
  ];

  configurePhase = ''
    runHook preConfigure

    cp -R ${finalAttrs.passthru.node_modules}/. .
    patchShebangs node_modules
    patchShebangs packages/*/node_modules

    runHook postConfigure
  '';

  env.NODE_OPTIONS = "--max-old-space-size=4096";
  env.OPENCODE_MODELS_SNAPSHOT = "${models-dev}/dist/_api.json";
  env.OPENCODE_DISABLE_MODELS_FETCH = true;
  env.OPENCODE_VERSION = finalAttrs.version;
  env.OPENCODE_CHANNEL = "prod";

  buildPhase = ''
    runHook preBuild

    cd ./packages/cli
    bun --bun ./script/build.ts --single --skip-install --skip-ripgrep --skip-web-ui
    bun --bun ../schema/script/config-schema.ts config.json
    substituteInPlace config.json \
      --replace-fail "https://models.dev/model-schema.json" \
                     "file://$out/share/model-schema.json"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 dist/cli-*/bin/opencode $out/bin/opencode
    wrapProgram $out/bin/opencode \
     --prefix PATH : ${
       lib.makeBinPath (
         [
           ripgrep
         ]
         ++ lib.optionals stdenv.hostPlatform.isDarwin [
           sysctl
         ]
       )
     } \
    ${lib.optionalString stdenv.hostPlatform.isLinux "--prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ wayland ]}"} \
    --set OPENCODE_DISABLE_AUTOUPDATE true \
    --run '
      # NOTE: Once this workaround is removed we should switch back to using
      # makeBinaryWrapper here.

      # Keep using the legacy nixpkgs OpenCode database when it exists so
      # existing sessions remain visible after the channel switch.

      data_home="''${XDG_DATA_HOME:-$HOME/.local/share}"
      legacy="$data_home/opencode/opencode-stable.db"
      canonical="$data_home/opencode/opencode.db"

      if [ -z "''${OPENCODE_DB:-}" ] \
        && [ -z "''${NIXPKGS_OPENCODE_DISABLE_LEGACY_DB_WORKAROUND:-}" ] \
        && [ -e "$legacy" ] \
        && [ ! -e "$canonical" ]; then
        export OPENCODE_DB="opencode-stable.db"
      fi
    '

    install -Dm644 ${models-dev.jsonschema} $out/share/model-schema.json
    install -Dm644 config.json $out/share/config.json
    install -Dm644 ../../services/site/public/tui.json $out/share/tui.json
    install -Dm644 ../../services/site/public/v1/docs/theme.json $out/share/theme.json

    runHook postInstall
  '';

  postInstall =
    lib.optionalString stdenv.hostPlatform.isDarwin ''
      codesign --force --sign - $out/bin/.opencode-wrapped
    ''
    + lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
      for shell in bash zsh fish; do
        $out/bin/opencode --completions "$shell" > "completion.$shell"
      done
      installShellCompletion --cmd opencode \
        --bash completion.bash --zsh completion.zsh --fish completion.fish
    '';

  dontStrip = true;

  nativeInstallCheckInputs = [
    versionCheckHook
    writableTmpDirAsHomeHook
  ];
  doInstallCheck = true;
  versionCheckKeepEnvironment = [
    "HOME"
    "OPENCODE_DISABLE_MODELS_FETCH"
  ];
  versionCheckProgramArg = "--version";

  passthru = {
    jsonschema = {
      config = "${finalAttrs.finalPackage}/share/config.json";
      theme = "${finalAttrs.finalPackage}/share/theme.json";
      tui = "${finalAttrs.finalPackage}/share/tui.json";
    };
    node_modules = node_modules finalAttrs;
  };

  meta = {
    description = "AI coding agent built for the terminal";
    homepage = "https://github.com/anomalyco/opencode";
    changelog = "https://github.com/anomalyco/opencode/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = [
      "aarch64-linux"
      "x86_64-linux"
      "aarch64-darwin"
    ];
    mainProgram = "opencode";
  };
})
