# VM-Vorlage der EduKSX-Suite: Ubuntu LTS mit Docker und dem gebauten Paket, eingerichtet wird beim ersten Start im Browser.
# Gebaut vom Workflow «vm»; von Hand auf Linux mit KVM, qemu und xorriso:
#
#   npm ci --prefix oberflaeche && npm run build --prefix oberflaeche && npm run build:vm --prefix oberflaeche
#   python3 werkzeuge/bauen.py
#   packer init vm && packer build -var "kennwort=$(openssl rand -hex 16)" vm
#   python3 werkzeuge/abbild.py
packer {
  required_plugins {
    qemu = {
      version = "= 1.1.8"
      source  = "github.com/hashicorp/qemu"
    }
  }
}

# Nur während des Baus; der Benutzer «packer» wird vor dem Ausschalten gelöscht
variable "kennwort" {
  type      = string
  sensitive = true
}

locals {
  wurzel  = abspath("${path.root}/..")
  version = trimspace(file("${local.wurzel}/VERSION"))
  ubuntu  = "https://cloud-images.ubuntu.com/releases/noble/release"
}

source "qemu" "vorlage" {
  iso_url          = "${local.ubuntu}/ubuntu-24.04-server-cloudimg-amd64.img"
  iso_checksum     = "file:${local.ubuntu}/SHA256SUMS"
  disk_image       = true
  disk_size        = "40G"
  disk_discard     = "unmap"
  disk_interface   = "virtio-scsi"
  format           = "qcow2"
  accelerator      = "kvm"
  cpu_model        = "host"
  cpus             = 2
  memory           = 4096
  headless         = true
  output_directory = "${local.wurzel}/dist/vm-bau"
  vm_name          = "vorlage.qcow2"

  cd_label = "cidata"
  cd_content = {
    "meta-data" = ""
    "user-data" = <<-YAML
      #cloud-config
      ssh_pwauth: true
      users:
        - name: packer
          plain_text_passwd: ${var.kennwort}
          lock_passwd: false
          shell: /bin/bash
          sudo: ALL=(ALL) NOPASSWD:ALL
    YAML
  }

  communicator     = "ssh"
  ssh_username     = "packer"
  ssh_password     = var.kennwort
  ssh_timeout      = "10m"
  shutdown_command = "sudo sh -c 'rm -f /etc/sudoers.d/90-cloud-init-users; userdel -f -r packer; rm -f /etc/ssh/ssh_host_*; systemctl poweroff'"
}

build {
  sources = ["source.qemu.vorlage"]

  provisioner "shell" {
    inline = ["mkdir /tmp/eduksx"]
  }
  provisioner "file" {
    sources = [
      "${local.wurzel}/dist/eduksx-suite-${local.version}.tar.gz",
      "${local.wurzel}/oberflaeche/dist-vm",
      "${path.root}/einrichtung.py",
      "${path.root}/dateien",
    ]
    destination = "/tmp/eduksx/"
  }
  provisioner "shell" {
    script          = "${path.root}/bereitstellen.sh"
    execute_command = "sudo sh '{{ .Path }}'"
  }
}
