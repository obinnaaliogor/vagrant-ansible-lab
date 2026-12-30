# Vagrant + VMware Fusion on Apple Silicon (ARM) - Ansible Lab Setup

## Prerequisites

- macOS on Apple Silicon (M1/M2/M3)
- VMware Fusion (free for personal use): https://www.vmware.com/products/desktop-hypervisor/workstation-and-fusion
- Vagrant: `brew install vagrant`

## Install VMware Provider for Vagrant

```bash
brew install --cask vagrant-vmware-utility
vagrant plugin install vagrant-vmware-desktop
```

## Fix: "Failed to enable device" Networking Error

If `vagrant up` fails with VMware networking errors, run:

```bash
sudo /Applications/VMware\ Fusion.app/Contents/Library/vmnet-cli --configure
sudo /Applications/VMware\ Fusion.app/Contents/Library/vmnet-cli --start
```

Then retry `vagrant up`.

## Vagrantfile (3-node Ansible lab)

```ruby
# -*- mode: ruby -*-
# vi: set ft=ruby :

Vagrant.configure("2") do |config|
  config.vm.box = "bento/ubuntu-22.04"

  config.vm.provider "vmware_desktop" do |v|
    v.memory = "1024"
    v.cpus = 1
  end

  config.vm.provision "shell", inline: <<-SHELL
    apt-get update
    apt-get install -y python3
  SHELL

  config.vm.define "control" do |ctrl|
    ctrl.vm.hostname = "control"
    ctrl.vm.network "private_network", ip: "192.168.56.10"
  end

  config.vm.define "node1" do |node|
    node.vm.hostname = "node1"
    node.vm.network "private_network", ip: "192.168.56.11"
  end

  config.vm.define "node2" do |node|
    node.vm.hostname = "node2"
    node.vm.network "private_network", ip: "192.168.56.12"
  end
end
```

## Usage

```bash
# Start all VMs
vagrant up --provider=vmware_desktop

# Check status
vagrant status

# SSH into machines
vagrant ssh control
vagrant ssh node1
vagrant ssh node2

# Stop all VMs
vagrant halt

# Destroy all VMs
vagrant destroy -f
```

## Setup SSH Key Auth (control → managed nodes)

From your host machine:

```bash
# 1. Generate key on control node
vagrant ssh control -c "ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N ''"

# 2. Get the public key
vagrant ssh control -c "cat ~/.ssh/id_ed25519.pub"

# 3. Copy the key to managed nodes (replace <PUBLIC_KEY> with output from step 2)
vagrant ssh node1 -c "echo '<PUBLIC_KEY>' >> ~/.ssh/authorized_keys"
vagrant ssh node2 -c "echo '<PUBLIC_KEY>' >> ~/.ssh/authorized_keys"

# 4. (Optional) Create ubuntu user on managed nodes with the key
vagrant ssh node1 -c "sudo useradd -m -s /bin/bash -G sudo ubuntu && sudo mkdir -p /home/ubuntu/.ssh && echo '<PUBLIC_KEY>' | sudo tee /home/ubuntu/.ssh/authorized_keys && sudo chown -R ubuntu:ubuntu /home/ubuntu/.ssh && sudo chmod 700 /home/ubuntu/.ssh && sudo chmod 600 /home/ubuntu/.ssh/authorized_keys && echo 'ubuntu ALL=(ALL) NOPASSWD:ALL' | sudo tee /etc/sudoers.d/ubuntu"
vagrant ssh node2 -c "sudo useradd -m -s /bin/bash -G sudo ubuntu && sudo mkdir -p /home/ubuntu/.ssh && echo '<PUBLIC_KEY>' | sudo tee /home/ubuntu/.ssh/authorized_keys && sudo chown -R ubuntu:ubuntu /home/ubuntu/.ssh && sudo chmod 700 /home/ubuntu/.ssh && sudo chmod 600 /home/ubuntu/.ssh/authorized_keys && echo 'ubuntu ALL=(ALL) NOPASSWD:ALL' | sudo tee /etc/sudoers.d/ubuntu"
```

## Test SSH from control node

```bash
vagrant ssh control
ssh vagrant@192.168.56.11   # node1
ssh vagrant@192.168.56.12   # node2
ssh ubuntu@192.168.56.11    # node1 (if ubuntu user created)
ssh ubuntu@192.168.56.12    # node2 (if ubuntu user created)
```

## Network Layout

| Machine | Hostname | IP             | Role               |
|---------|----------|----------------|--------------------|
| control | control  | 192.168.56.10  | Ansible controller |
| node1   | node1    | 192.168.56.11  | Managed node       |
| node2   | node2    | 192.168.56.12  | Managed node       |

## Notes

- **VirtualBox does NOT work** on Apple Silicon — it can't run x86 VMs on ARM.
- **QEMU works** but lacks private networking (VMs can't talk to each other).
- **VMware Fusion** is the best option — full ARM support with private networking.
- The `bento/ubuntu-22.04` box auto-selects the ARM64 variant on Apple Silicon.
- Default user is `vagrant` (not `ubuntu`) on bento boxes.

## Germany Paperwork web VM

The `web` VM runs the Germany Paperwork application with Docker Compose and Nginx. It uses the application repository at `../germany-paperwork-assistant` through an rsync synced folder.

Start the VM:

```bash
vagrant up web --provider=vmware_desktop
vagrant rsync web
vagrant provision web
```

The VM uses private address `192.168.56.13` and forwards the Mac's ports 80 and 443 to the VM. The application is available locally through Nginx after provisioning. PostgreSQL is not exposed outside the VM.

## Public access through Cloudflare Tunnel

The pilot is exposed with a Cloudflare Tunnel, so the router needs no port forwarding and the Mac needs no public IP. Traffic flows Cloudflare edge, `cloudflared` in the VM, Nginx on port 80, then the app on `127.0.0.1:3000`.

1. In Cloudflare Zero Trust, create a tunnel and add two published routes, both HTTP to `localhost:80`: `germanypaperwork.de` and `www.germanypaperwork.de`.
2. Create proxied CNAME records for both names pointing at `<tunnel-id>.cfargotunnel.com`.
3. Save the tunnel token in `~/.cloudflared-tunnel-token` (`chmod 600`) or export `CF_TUNNEL_TOKEN`, then run:

```bash
bash enable-tunnel.sh
```

The script installs `cloudflared` in the `web` VM, writes `/etc/cloudflared/token` and enables the systemd service. Do not commit the token.

The VM resolver is set to `1.1.1.1` and `1.0.0.1` in `/etc/systemd/resolved.conf.d/cloudflare.conf`. The default VMware resolver returns one SRV record, and `cloudflared` needs at least two regions.

Check the result:

```bash
vagrant ssh web -c 'systemctl is-active cloudflared nginx docker'
curl -I https://germanypaperwork.de/en
```

Keep the Mac awake while the pilot is running, in a separate terminal:

```bash
bash keep-awake.sh
```

`caffeinate` prevents idle sleep but does not protect against reboots, power loss or VMware failures.

`enable-tls.sh` (Let's Encrypt through Nginx) is only for exposing the Mac directly with router port forwarding. It is not needed with the tunnel.

Full details and troubleshooting are in `docs/deployment.md` in the `germany-paperwork-assistant` repository.
