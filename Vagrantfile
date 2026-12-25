# -*- mode: ruby -*-
# vi: set ft=ruby :

Vagrant.configure("2") do |config|
  app_path = File.expand_path("../germany-paperwork-assistant", __dir__)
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

  # Public web pilot: Nginx terminates traffic on the Mac's forwarded ports
  # and proxies to the Docker Compose app inside this VM.
  config.vm.define "web" do |web|
    web.vm.hostname = "germanypaperwork-web"
    web.vm.network "private_network", ip: "192.168.56.13"
    web.vm.network "forwarded_port", guest: 80, host: 80, host_ip: "0.0.0.0", auto_correct: false
    web.vm.network "forwarded_port", guest: 443, host: 443, host_ip: "0.0.0.0", auto_correct: false
    web.vm.synced_folder app_path, "/opt/germany-paperwork-assistant", type: "rsync", rsync__exclude: [".git/", "node_modules/", ".next/", ".env"]
    web.vm.provider "vmware_desktop" do |v|
      v.memory = "2048"
      v.cpus = 2
    end
    web.vm.provision "shell", path: "provision-web.sh"
  end
end
