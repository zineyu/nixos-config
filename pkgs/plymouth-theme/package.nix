# 极简 NixOS Plymouth 主题：Catppuccin Macchiato 深蓝灰底色（#24273a）+
# NixOS 彩色雪花徽标 + 蓝色进度条（#8aadf4）。
{
  fetchurl,
  imagemagick,
  lib,
  resvg,
  runCommand,
}: let
  logoSvg = fetchurl {
    url = "https://raw.githubusercontent.com/NixOS/nixos-artwork/master/logo/nix-snowflake-colours.svg";
    hash = "sha256-43taHBHoFJbp1GrwSQiVGtprq6pBbWcKquSTTM6RLrI=";
  };

  themeName = "nixos-macchiato";
in
  runCommand "plymouth-theme-${themeName}" {
    nativeBuildInputs = [
      imagemagick
      resvg
    ];
    passthru.noUpstream = true;
    meta = {
      description = "Minimalist NixOS Plymouth boot theme with Catppuccin Macchiato colors";
      platforms = lib.platforms.linux;
    };
  } ''
    themeDir="$out/share/plymouth/themes/${themeName}"
    mkdir -p "$themeDir"

    # 矢量栅格化 NixOS 徽标（220px）
    resvg -w 220 -h 220 "${logoSvg}" "$themeDir/logo.png"

    # 进度条底槽（Surface 0: #363a4f）与进度填充（Blue: #8aadf4），圆角 4px
    magick -size 320x8 xc:none -fill "#363a4f" -draw "roundrectangle 0,0 319,7 4,4" "$themeDir/progress_box.png"
    magick -size 320x8 xc:none -fill "#8aadf4" -draw "roundrectangle 0,0 319,7 4,4" "$themeDir/progress_bar.png"

    cat > "$themeDir/${themeName}.script" << 'EOF'
    Window.SetBackgroundTopColor(0.141, 0.153, 0.227);
    Window.SetBackgroundBottomColor(0.141, 0.153, 0.227);

    logo.image = Image("logo.png");
    logo.sprite = Sprite(logo.image);
    logo.sprite.SetX(Window.GetX() + (Window.GetWidth() - logo.image.GetWidth()) / 2);
    logo.sprite.SetY(Window.GetY() + (Window.GetHeight() - logo.image.GetHeight()) / 2 - 28);
    logo.sprite.SetZ(10);

    progress_box.image = Image("progress_box.png");
    progress_box.sprite = Sprite(progress_box.image);
    progress_box.x = Window.GetX() + (Window.GetWidth() - progress_box.image.GetWidth()) / 2;
    progress_box.y = Window.GetY() + (Window.GetHeight() + logo.image.GetHeight()) / 2 + 12;
    progress_box.sprite.SetPosition(progress_box.x, progress_box.y, 10);

    progress_bar.original_image = Image("progress_bar.png");
    progress_bar.sprite = Sprite();
    progress_bar.sprite.SetPosition(progress_box.x, progress_box.y, 20);

    fun progress_callback(duration, progress) {
      if (progress <= 0) {
        progress_bar.sprite.SetOpacity(0);
      } else {
        width = Math.Int(progress_bar.original_image.GetWidth() * progress);
        if (width < 8) width = 8;
        progress_bar.image = progress_bar.original_image.Scale(width, progress_bar.original_image.GetHeight());
        progress_bar.sprite.SetImage(progress_bar.image);
        progress_bar.sprite.SetOpacity(1);
      }
    }

    Plymouth.SetBootProgressFunction(progress_callback);
    EOF

    cat > "$themeDir/${themeName}.plymouth" << EOF
    [Plymouth Theme]
    Name=NixOS Macchiato
    Description=Minimalist NixOS snowflake logo with Catppuccin Macchiato progress bar
    ModuleName=script

    [script]
    ImageDir=$themeDir
    ScriptFile=$themeDir/${themeName}.script
    EOF
  ''
