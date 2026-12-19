# pinentry-w32 是 Windows 程序：WSL2 里的 gpg-agent 调它弹出原生的 Windows
# 密码框，不依赖 WSLg（WAYLAND_DISPLAY / DISPLAY），避免 WSLg 合成器异常或
# 焦点/输入法/DPI 问题。
#
# 与 units/win32yank/ 相同，这里用 mingw 目标交叉编译出 x86_64-pc-windows-gnu
# 的 PE 可执行文件，产物由 WSL interop 直接执行（`/nix/store/…/bin/pinentry-w32.exe`）。
# 源码与补丁直接复用 nixpkgs 的 pinentry-tty，随 flake.lock 自动同步上游版本，
# 因此标记 passthru.noUpstream = true。
{
  lib,
  pkgs,
  pkgsCross,
}: let
  crossPkgs = pkgsCross.mingw-msvcrt-x86_64;
in
  crossPkgs.stdenv.mkDerivation {
    pname = "pinentry-w32";
    inherit (pkgs.pinentry-tty) version src patches;

    nativeBuildInputs = [
      pkgs.pkg-config
      pkgs.autoreconfHook
    ];

    buildInputs = [
      crossPkgs.libgpg-error
      crossPkgs.libassuan
    ];

    configureFlags = [
      "--with-libgpg-error-prefix=${crossPkgs.libgpg-error.dev}"
      "--with-libassuan-prefix=${crossPkgs.libassuan.dev}"
      "--disable-libsecret"
      "--enable-pinentry-w32"
      "--disable-pinentry-curses"
      "--disable-pinentry-tty"
      "--disable-pinentry-gtk2"
      "--disable-pinentry-gnome3"
      "--disable-pinentry-qt"
      "--disable-pinentry-qt5"
      "--disable-pinentry-emacs"
      "--disable-pinentry-fltk"
      "--disable-pinentry-efl"
    ];

    # mingw stdenv 会把依赖的 DLL 以符号链接形式放进 $out/bin/；Windows 加载器
    # 通过 WSL interop 访问 \\wsl.localhost 时无法解析 Linux 符号链接，因此解引用
    # 为真实文件。
    postFixup = ''
      for f in "$out"/bin/*.dll; do
        if [ -L "$f" ]; then
          target=$(readlink -f "$f")
          rm "$f"
          install -m 0755 "$target" "$f"
        fi
      done
    '';

    passthru.noUpstream = true;

    meta = {
      description = "Windows native pinentry GUI (cross-compiled for WSL interop)";
      homepage = "https://gnupg.org/software/pinentry/index.html";
      license = lib.licenses.gpl2Plus;
      mainProgram = "pinentry-w32.exe";
      # 仅在 WSL（Linux）侧构建使用；crossPkgs 的 hostPlatform 是 x86_64-windows，
      # 必须同时包含它才能通过 derivation 自身的 meta 检查，同时将 darwin 排除在外。
      platforms = lib.platforms.linux ++ ["x86_64-windows"];
    };
  }
