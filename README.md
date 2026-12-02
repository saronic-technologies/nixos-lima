# nixos-lima

A Nix flake that builds NixOS VM images for [Lima](https://lima-vm.io) and provides a NixOS module for Lima boot-time support. The module configures the VM at first boot using Lima userdata and runs `lima-guestagent` as a systemd service.

## Requirements

This VM is specifically configured for Apple Silicon Macs.

## Installation

1. Install Lima (via Homebrew, Nix, or the [Lima docs](https://lima-vm.io/docs/installation/))
2. Install Rosetta 2, which the VM uses to run x86_64 Linux binaries:

```bash
softwareupdate --install-rosetta --agree-to-license
```

3. Start the VM:

```bash
limactl create --name nixos https://github.com/saronic-technologies/nixos-lima/releases/latest/download/lima.yaml
limactl start nixos
```

`limactl create` opens an editor to review and customize the config before the VM is created. The defaults are 4 CPUs, 8GiB of memory and a 128GiB disk; you can override them inline:

```bash
limactl create --name nixos --cpus 8 --memory 16 --disk 256 https://github.com/saronic-technologies/nixos-lima/releases/latest/download/lima.yaml
```

4. Open a shell in the VM:

```bash
limactl shell nixos
```

## Modifying the Config

Three files control the VM:

- **`image.nix`** — Base NixOS configuration: packages, boot, filesystems, Nix daemon settings
- **`lima.nix`** — Lima module: user creation, SSH keys, mounts, and `lima-guestagent`
- **`lima.yaml`** — Lima VM settings: CPU, memory, disk size, host mounts, port forwarding. In the repository it points at a locally built image; each release publishes a copy that points at that release's image

If you already have a running VM, use `nixos-rebuild` to apply changes — no need to rebuild the image. Build a new image when you need a fresh VM from scratch or want to distribute an updated image.

## Rebuilding

### Apply config changes to a running VM

Changes are applied with `nixos-rebuild`, run from inside the VM with the repo directory accessible. Pick the configuration that matches your VM:

```bash
sudo nixos-rebuild switch --flake .#nixos              # standard NixOS config
sudo nixos-rebuild switch --flake .#nixos-determinate  # Determinate Nix config
```

The default dev shell also provides `apply-nix-config`, a small helper that runs the same `nixos-rebuild` commands for you. Use whichever you prefer:

```bash
nix develop --command apply-nix-config                # standard NixOS config
nix develop --command apply-nix-config --determinate  # Determinate Nix config
```

Restart the VM after rebuilding to re-run `lima-init` and restore shared mounts:

```bash
limactl restart nixos
```

### Build a new image

Building requires a Linux host or builder. The running VM itself can build images if the repo is mounted from the host.

```bash
nix build .#packages.aarch64-linux.nixos-image               # standard image
nix build .#packages.aarch64-linux.nixos-determinate-image   # Determinate Nix image
```

The image is written to `./result/nixos.qcow2`. To print its sha512 hash, run `sha512sum result/nixos.qcow2`. The `lima.yaml` in the repository already points at `./result/nixos.qcow2`, so to use a locally built image, recreate the VM from the repo directory:

```bash
limactl delete nixos
limactl start --name nixos lima.yaml
```
