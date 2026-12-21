{
  lib,
  stdenv,
  writeShellApplication,
  curl,
  git,
  nix,
  stdenvNoCC,
  fetchurl,
  fetchFromGitHub,
  rustPlatform,
  fetchPnpmDeps,
  pnpmConfigHook,
  cargo-tauri,
  nodejs_22,
  pnpm_10,
  mold,
  jq,
  perl,
  pkg-config,
  openssl,
  aws-lc,
  makeDesktopItem,
  copyDesktopItems,
  desktop-file-utils,
  imagemagick,
  wrapGAppsHook3,
  webkitgtk_4_1,
  gtk3,
  libappindicator-gtk3,
  libayatana-appindicator,
  librsvg,
  glib,
  glib-networking,
  dbus,
  at-spi2-atk,
  atkmm,
  cairo,
  gdk-pixbuf,
  harfbuzz,
  pango,
  xdotool,
  libx11,
  libxext,
  libxfixes,
}:
if stdenv.hostPlatform.isDarwin
then
  stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "dbx-desktop";
    version = "0.6.83-beta.20261216.1";
    # 上游 release tag 与资产名中的版本可能不同（tag v0.6.65 对应资产
    # DBX_0.6.65-beta.20261103.1_arm64.app.tar.gz），故单独声明 tag。
    releaseTag = "0.6.83";

    src = fetchurl {
      url = "https://github.com/t8y2/dbx/releases/download/v${finalAttrs.releaseTag}/DBX_${finalAttrs.version}_arm64.app.tar.gz";
      hash = "sha256-HF+/TfculWW7BkUX0mirtB9HjZURUJPSsyKNymbb2pQ=";
    };

    sourceRoot = ".";

    installPhase = ''
      runHook preInstall

      mkdir -p "$out/Applications"
      cp -R DBX.app "$out/Applications/"

      runHook postInstall
    '';

    # Keep the upstream Developer ID signature and notarization ticket intact.
    dontFixup = true;

    meta = {
      description = "Open-source database management tool";
      homepage = "https://github.com/t8y2/dbx";
      license = lib.licenses.asl20;
      sourceProvenance = with lib.sourceTypes; [binaryNativeCode];
      platforms = ["aarch64-darwin"];
      mainProgram = "dbx";
    };
  })
else
  rustPlatform.buildRustPackage (finalAttrs: {
    pname = "dbx-desktop";
    version = "0.6.83-beta.20261216.1";

    src = fetchFromGitHub {
      owner = "t8y2";
      repo = "dbx";
      rev = "feab235405d6163063bef831c8b0c7a5fb35e3d7";
      hash = "sha256-nm0KmmTNA5BrDVBnrxK+ySaxILU/Jf7a1EquaZw7epA=";
    };

    # 上游 packageManager 为 pnpm@10.34.x，其 package.json 里的 pnpm.overrides
    # 与 pnpm-lock.yaml 的 overrides 段匹配；pnpm 11+ 只读 pnpm-workspace.yaml
    # 的 overrides，会报 ERR_PNPM_LOCKFILE_CONFIG_MISMATCH，故显式钉 pnpm_10。
    pnpmDeps = fetchPnpmDeps {
      inherit (finalAttrs) pname version src;
      pnpm = pnpm_10;
      fetcherVersion = 4;
      hash = "sha256-hQyJQvIhZ7XsX4kOWvfbLbNJ0GM5IwMs338WRO6H1LM=";
    };

    useFetchCargoVendor = true;
    cargoHash = "sha256-H3QjLFP8XHm1b1OhliL6tdqOsewuDQONQz031hKLFKs=";

    nativeBuildInputs = [
      nodejs_22
      pnpm_10
      pnpmConfigHook
      cargo-tauri
      jq
      perl
      pkg-config
      mold
      copyDesktopItems
      desktop-file-utils
      imagemagick
      wrapGAppsHook3
    ];

    buildInputs = [
      openssl
      # rustls 的 aws-lc-rs 后端会编译 aws-lc-sys；nixpkgs 的 cargo setup hook
      # 全局导出 AWS_LC_SYS_USE_SYSTEM=1（见 pkgs/build-support/rust/hooks/
      # cargo-setup-hook.sh），即要求链接系统 AWS-LC，否则 build script panic。
      # aws-lc-sys >= 0.42 靠 pkg-config 发现它（模块 aws-lc / libcrypto-awslc，
      # 需要 dev 输出里的 share/rust/aws_lc_bindings.rs）。
      aws-lc
      webkitgtk_4_1
      gtk3
      libappindicator-gtk3
      libayatana-appindicator
      librsvg
      glib
      glib-networking
      dbus
      at-spi2-atk
      atkmm
      cairo
      gdk-pixbuf
      harfbuzz
      pango
      xdotool
      libx11
      libxext
      libxfixes
    ];

    env = {
      # 不要设 OPENSSL_DIR / OPENSSL_INCLUDE_DIR / OPENSSL_LIB_DIR：aws-lc-sys 的
      # system 探测只在"这些变量全未设置"时才回退到 pkg-config，否则只会拿
      # OPENSSL_* 指向的普通 OpenSSL 当候选并因缺少 AWS-LC 标记而失败。
      # openssl-sys 本身由 cargo setup hook 的 OPENSSL_NO_VENDOR=1 + pkg-config 处理。
      TAURI_SKIP_DEVSERVER_CHECK = "true";

      CARGO_PROFILE_RELEASE_LTO = "thin";
      CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
    };

    RUSTFLAGS = [
      "-C"
      "link-arg=-fuse-ld=mold"
    ];

    PKG_CONFIG_PATH = lib.makeSearchPath "lib/pkgconfig" [
      openssl.dev
      aws-lc.dev
      webkitgtk_4_1.dev
      gtk3.dev
      glib.dev
      cairo.dev
      gdk-pixbuf.dev
      harfbuzz.dev
      pango.dev
      at-spi2-atk.dev
    ];

    desktopItem = makeDesktopItem {
      name = "dbx";
      type = "Application";
      exec = "dbx %u";
      icon = "dbx";
      desktopName = "DBX";
      genericName = "Database Management Tool";
      comment = "Open-source database management tool for 100+ databases";
      categories = [
        "Development"
        "Database"
      ];
      keywords = [
        "database"
        "sql"
        "client"
        "mysql"
        "postgresql"
        "mongodb"
        "redis"
      ];
      startupWMClass = "DBX";
      terminal = false;
      mimeTypes = [
        "application/sql"
        "x-scheme-handler/dbx"
      ];
    };

    preConfigure = ''
      export HOME=$TMPDIR
      # package.json 的 "packageManager" 字段会让 pnpm 通过 corepack 联网
      # 校验版本，沙箱内必须移除（用 jq 避免留下尾逗号）。
      if [ -f package.json ]; then
        jq 'del(.packageManager)' package.json > package.json.tmp \
          && mv package.json.tmp package.json
      fi
    '';

    buildPhase = ''
      runHook preBuild

      cargo tauri build --no-bundle

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin
      cp target/release/dbx $out/bin/dbx

      if [ -d src-tauri/icons ]; then
        for size in 32 128; do
          if [ -f "src-tauri/icons/''${size}x''${size}.png" ]; then
            mkdir -p "$out/share/icons/hicolor/''${size}x''${size}/apps"
            cp "src-tauri/icons/''${size}x''${size}.png" \
              "$out/share/icons/hicolor/''${size}x''${size}/apps/dbx.png"
          fi
        done

        if [ -f "src-tauri/icons/128x128@2x.png" ]; then
          mkdir -p "$out/share/icons/hicolor/256x256/apps"
          cp "src-tauri/icons/128x128@2x.png" \
            "$out/share/icons/hicolor/256x256/apps/dbx.png"
        fi

        for size in 16 48 64; do
          mkdir -p "$out/share/icons/hicolor/''${size}x''${size}/apps"
          if [ "$size" -le 32 ] && [ -f "src-tauri/icons/32x32.png" ]; then
            src="src-tauri/icons/32x32.png"
          elif [ -f "src-tauri/icons/128x128.png" ]; then
            src="src-tauri/icons/128x128.png"
          else
            continue
          fi
          magick "$src" -resize "''${size}x''${size}" \
            "$out/share/icons/hicolor/''${size}x''${size}/apps/dbx.png"
        done

        if [ -f "src-tauri/icons/icon.png" ]; then
          mkdir -p "$out/share/icons/hicolor/512x512/apps"
          cp "src-tauri/icons/icon.png" \
            "$out/share/icons/hicolor/512x512/apps/dbx.png"
        fi
      fi

      mkdir -p $out/share/applications
      cp ${finalAttrs.desktopItem}/share/applications/dbx.desktop \
        $out/share/applications/dbx.desktop
      desktop-file-validate $out/share/applications/dbx.desktop

      runHook postInstall
    '';

    # libappindicator-sys 运行时 dlopen 库文件，dlopen 不读 RPATH，
    # 需经 wrapGAppsHook3 的 gappsWrapperArgs 注入 LD_LIBRARY_PATH。
    preFixup = ''
      gappsWrapperArgs+=(
        --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          libappindicator-gtk3
          libayatana-appindicator
        ]
      }"
      )
    '';

    doCheck = false;

    passthru.updateScript = writeShellApplication {
      name = "update-dbx-desktop";
      runtimeInputs = [
        curl
        jq
        git
        nix
        perl
      ];
      text = builtins.readFile ./update.sh;
    };

    meta = {
      description = "Open-source database management tool (Tauri 2)";
      homepage = "https://github.com/t8y2/dbx";
      license = lib.licenses.asl20;
      platforms = lib.platforms.linux;
      mainProgram = "dbx";
    };
  })
