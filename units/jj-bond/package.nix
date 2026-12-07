{
  lib,
  rustPlatform,
  fetchFromGitHub,
  writeShellApplication,
  nix-update,
  git,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "jj-bond";
  version = "0.1.9";

  src = fetchFromGitHub {
    owner = "TD-Sky";
    repo = "jj-bond";
    rev = "v${finalAttrs.version}";
    hash = "sha256-r9dyF1VUKeyRYvY7oIQXtrcOpcgLGJjujQGrXVxKcpc=";
  };

  cargoHash = "sha256-RNORw0xN3NByg2XrYQdvyMDd6QC3s8nc+YZYUYzLob8=";

  passthru.updateScript =
    import ../../lib/mkUpdateScript.nix
    {
      inherit writeShellApplication nix-update git lib;
    }
    {
      name = "update-jj-bond";
      attr = "jj-bond";
      verifyCargoVendor = true;
    };

  meta = {
    description = "Jujutsu TUI";
    homepage = "https://github.com/TD-Sky/jj-bond";
    license = lib.licenses.mit;
    mainProgram = "jb";
  };
})
