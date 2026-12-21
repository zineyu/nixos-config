{
  lib,
  stdenv,
  buildNpmPackage,
  nodejs_22,
  autoPatchelfHook,
}:
buildNpmPackage {
  pname = "pi-fff";
  version = "0.9.0";

  src = ./.;

  npmDepsHash = "sha256-ZVlnvtD+JlhMu0xZodwWNGwBhjUaA9lamxxQayhSlf0=";

  # peer 依赖由 pi 自己以虚拟模块提供；装上副本会让扩展解析到另一份 pi，丢掉键位配置。
  npmInstallFlags = [
    "--omit=dev"
    "--omit=peer"
  ];

  dontNpmBuild = true;

  nodejs = nodejs_22;

  passthru.noUpstream = true;

  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [autoPatchelfHook];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [stdenv.cc.cc.lib];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -R extensions node_modules package.json README.md CHANGELOG.md NOTICE.md "$out/"

    rmdir "$out"/node_modules/{@earendil-works,@esbuild,@isaacs,@pkgjs,@types} 2>/dev/null || true

    runHook postInstall
  '';

  meta = {
    description = "FFF-powered fuzzy file and content search extension for pi";
    homepage = "https://github.com/bacnh85/pi-extensions/tree/main/pi-fff";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [binaryNativeCode];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
  };
}
