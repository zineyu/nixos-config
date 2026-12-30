{
  lib,
  pkgs,
  pkgsCross,
  rustPlatform,
  fetchFromGitHub,
}: let
  crossPkgs = pkgsCross.mingw-msvcrt-x86_64;
in
  crossPkgs.rustPlatform.buildRustPackage (finalAttrs: {
    pname = "win32yank";
    version = "0.1.1";

    src = fetchFromGitHub {
      owner = "equalsraf";
      repo = "win32yank";
      tag = "v${finalAttrs.version}";
      hash = "sha256-JiPuev7Mr+xzH90HMiV7n7je0cKZQf2PcHcSgPVlT4w=";
    };

    # cargoSetupPostPatchHook 会校验 src/Cargo.lock 与 vendor 目录一致，因此 lock 必须在它
    # 之前就位：postPatch 是 patchPhase 的首个 hook，先于注册的 hook 执行。
    postPatch = ''
      install -m 0644 ${./Cargo.lock} Cargo.lock
    '';

    cargoDeps = rustPlatform.importCargoLock {
      lockFile = ./Cargo.lock;
    };

    # Windows 目标无法在 Linux 上运行，`cargo test` 没有意义。
    doCheck = false;

    # lock 随 package.nix 维护，故开启 --generate-lockfile：版本变化时 nix-update 用新源码
    # 重生 ./Cargo.lock（依赖集合变了会让 vendor 目录与 lock 对不上）。
    passthru.updateScript = import ../../lib/mkUpdateScript.nix pkgs {
      attr = "win32yank";
      generateLockfile = true;
    };

    meta = {
      description = "Command-line access to the Windows clipboard (for WSL)";
      homepage = "https://github.com/equalsraf/win32yank";
      license = lib.licenses.mit;
      mainProgram = "win32yank.exe";
      # 仅在 WSL（Linux）侧构建使用；crossPkgs 的 hostPlatform 是 x86_64-windows，
      # 必须同时包含它才能通过 derivation 自身的 meta 检查，同时将 darwin 排除在外。
      platforms = lib.platforms.linux ++ ["x86_64-windows"];
    };
  })
