{hostname, ...}: {
  sops = {
    defaultSopsFile = ../../../secrets + "/${hostname}.yaml";
    age = {
      keyFile = "/var/lib/sops-nix/key.txt";
      sshKeyPaths = [];
    };
  };
}
