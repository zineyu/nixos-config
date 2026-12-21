{
  pkgs,
  vars,
  ...
}: {
  users.users.zine = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
    ];
    shell = pkgs.fish;
    openssh.authorizedKeys.keys = [vars.ssh.zinePublicKey];
  };
}
