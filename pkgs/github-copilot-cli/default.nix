{ lib
, stdenv
, autoPatchelfHook
, fetchurl
, makeBinaryWrapper
, bash
, versionCheckHook
}:

let
  version = "1.0.129";

  sources = {
    x86_64-linux = {
      name = "copilot-linux-x64";
      hash = "sha256-tQWjImh2VD5fJKIP4AkWuA7OjTSaeOerbTfcs2i934c=";
    };
    aarch64-linux = {
      name = "copilot-linux-arm64";
      hash = "sha256-z1REP8GjJPpy6xpalPIvYiJStUv0OvfJ2OiS8VXqZwE=";
    };
    x86_64-darwin = {
      name = "copilot-darwin-x64";
      hash = "sha256-QyRClRR6jNNoJjdNWGnSuBu/VP6rJ2MvxUrA3AxtxNs=";
    };
    aarch64-darwin = {
      name = "copilot-darwin-arm64";
      hash = "sha256-J7/nNYA9mzqr/h1WpWRn4ltlExQhnFf3xGV3QtbPE5c=";
    };
  };

  srcConfig = sources.${stdenv.hostPlatform.system}
    or (throw "Unsupported system: ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation (finalAttrs: {
  pname = "github-copilot-cli";
  inherit version;

  src = fetchurl {
    url = "https://github.com/github/copilot-cli/releases/download/v${finalAttrs.version}/${srcConfig.name}.tar.gz";
    inherit (srcConfig) hash;
  };

  nativeBuildInputs = [ makeBinaryWrapper ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ stdenv.cc.cc.lib ];
  sourceRoot = ".";
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 copilot $out/libexec/copilot
    runHook postInstall
  '';

  postInstall = ''
    makeWrapper $out/libexec/copilot $out/bin/copilot \
      --add-flags "--no-auto-update" \
      --prefix PATH : "${lib.makeBinPath [ bash ]}"
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = !stdenv.hostPlatform.isDarwin;

  meta = {
    description = "GitHub Copilot CLI brings the power of Copilot coding agent directly to your terminal";
    homepage = "https://github.com/github/copilot-cli";
    changelog = "https://github.com/github/copilot-cli/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.unfree;
    mainProgram = "copilot";
    platforms = lib.attrNames sources;
  };
})
