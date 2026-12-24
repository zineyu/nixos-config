# penro-loop 有 npm 运行时依赖（js-tiktoken），源码目录不能直接链接进
# ~/.pi/agent/extensions，只能构建出带 node_modules 的产物。
{
  lib,
  buildNpmPackage,
  nodejs_22,
}:
buildNpmPackage {
  pname = "penro-loop";
  version = "1.2.0";

  src = ./.;

  # nix run nixpkgs#prefetch-npm-deps -- ./package-lock.json
  npmDepsHash = "sha256-L6BuqxM2aXE97tVwuTBDkCqP1puicfqCCAsJqbvTPHA=";

  # peer 依赖由 pi 自己以虚拟模块提供；装上副本会让扩展解析到另一份 pi，丢掉键位配置。
  npmInstallFlags = [
    "--omit=dev"
    "--omit=peer"
  ];

  # 没有构建步骤：扩展是 jiti 直接加载的 TypeScript。
  dontNpmBuild = true;

  nodejs = nodejs_22;

  # 源码随仓库 vendored，版本与 package-lock.json 手动同步上游：
  # flake 的 checks.update-scripts 因此跳过它（其他自定义包都必须有 updateScript）。
  passthru.noUpstream = true;

  # 扩展目录本身：package.json 的 pi.extensions 指向 ./integrations/pi.ts，
  # node_modules 与它同级，扩展内的 import 按目录向上解析得到。
  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -R src integrations node_modules "$out/"
    cp package.json README.md CHANGELOG.md SECURITY.md LICENSE "$out/"

    runHook postInstall
  '';

  meta = {
    description = "Cache-economic context self-management extension for pi";
    homepage = "https://github.com/muzhi-xie/penro-loop";
    license = lib.licenses.asl20;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
  };
}
