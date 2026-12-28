# nixos-lima

A Nix flake that builds NixOS VM images for [Lima](https://lima-vm.io) on Apple Silicon Macs, plus a NixOS module for Lima support. On every boot the module sets up the VM from Lima's userdata (user, SSH keys, host mounts) and runs `lima-guestagent` as a systemd service.

## Installation

Requires an Apple Silicon Mac.

1. Install Lima with Homebrew or Nix (see the [Lima docs](https://lima-vm.io/docs/installation/) for other options):

   ```bash
   brew install lima                 # Homebrew
   nix profile install nixpkgs#lima  # Nix
   ```

2. Install Rosetta 2, which the VM uses to run x86_64 Linux binaries:

   ```bash
   softwareupdate --install-rosetta --agree-to-license
   ```

3. Create and start the VM:

   ```bash
   limactl create --name nixos https://github.com/saronic-technologies/nixos-lima/releases/latest/download/lima.yaml
   limactl start nixos
   ```

   `limactl create` lets you review and edit the config before the VM is created. The defaults are 4 CPUs, 8GiB of memory and a 128GiB disk; you can override them inline:

   ```bash
   limactl create --name nixos --cpus 8 --memory 16 --disk 256 https://github.com/saronic-technologies/nixos-lima/releases/latest/download/lima.yaml
   ```

4. Open a shell in the VM:

   ```bash
   limactl shell nixos
   ```

The released image runs [Determinate Nix](https://determinate.systems/nix). Your home directory on the Mac host is mounted writable in the VM at the same path.

## Customizing the VM

Three files control the VM:

- **`image.nix`** — Base NixOS configuration: packages, boot, filesystems, Nix daemon settings
- **`lima.nix`** — Lima module: user creation, SSH keys, mounts, and `lima-guestagent`
- **`lima.yaml`** — Lima VM settings: CPU, memory, disk size, host mounts, port forwarding. In the repository it points at a locally built image; each release publishes a copy that points at that release's image

To change a VM you already have, apply the config to it. Build a new image only when you want a fresh VM from scratch or an image to distribute.

### Apply config changes to a running VM

1. Clone this repository inside the VM:

   ```bash
   git clone https://github.com/saronic-technologies/nixos-lima.git
   cd nixos-lima
   ```

2. Edit the Nix files. For example, add packages to `environment.systemPackages` in `image.nix`.
3. Apply the config with `nixos-rebuild`:

   ```bash
   sudo nixos-rebuild boot --flake .#nixos-determinate  # with Determinate Nix (released image)
   sudo nixos-rebuild boot --flake .#nixos              # with upstream Nix
   ```

   The dev shell provides `apply-nix-config`, a helper that runs the same commands:

   ```bash
   nix develop --command apply-nix-config --determinate  # with Determinate Nix (released image)
   nix develop --command apply-nix-config                # with upstream Nix
   ```

   `boot` installs the config without changing the running VM. Avoid `switch`: it unmounts the directories shared from the host, and fails when this repository is on one of them.

4. On the host, restart the VM to start using the new config:

   ```bash
   limactl restart nixos
   ```

### Build a new image

These steps build the image inside the running VM, then create a VM from the new image. Steps 1 to 4 run in the VM and step 5 runs on the host.

1. Clone this repository, as in step 1 above.
2. Edit the Nix files, and `lima.yaml` if you want different VM settings.
3. Build the image:

   ```bash
   nix build .#packages.aarch64-linux.nixos-determinate-image   # with Determinate Nix
   nix build .#packages.aarch64-linux.nixos-image               # with upstream Nix
   ```

4. Copy the image and `lima.yaml` to the host. The image is written to `./result/nixos.qcow2`, but `result` is a link into the VM's Nix store, which the host cannot read. Copy both files into one directory the host can reach, such as a directory under your host home directory, which is mounted in the VM at the same path:

   ```bash
   mkdir -p /Users/<you>/nixos-image
   cp -fL result/nixos.qcow2 lima.yaml /Users/<you>/nixos-image/
   ```

   Keep the two files together: `lima.yaml` points at `./nixos.qcow2`.

5. On the host, create a VM from that directory:

   ```bash
   cd ~/nixos-image
   limactl delete --force nixos  # optional: only to reuse the name
   limactl start --name nixos lima.yaml
   ```

   Deleting the existing VM is optional. To keep it, skip the `delete` and give the new VM a different name, such as `--name nixos-new`. If you do delete it, everything not on a path mounted from the host is discarded, so copy out anything you want to keep first.
