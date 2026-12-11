packer {
  required_plugins {
    yandex = {
      version = "1.1.3"
      source  = "github.com/hashicorp/yandex"
    }
    ansible = {
      version = "1.1.6"
      source  = "github.com/hashicorp/ansible"
    }
  }
}

variable "folder_id" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "zone" {
  type    = string
  default = "ru-central1-a"
}

variable "security_group_ids" {
  type    = list(string)
  default = []
}

locals {
  lab_labels = { lab = "cloudlab13" }
}

source "yandex" "cloudlab" {
  folder_id              = var.folder_id
  source_image_folder_id = "standard-images"
  source_image_family    = "ubuntu-2404-lts"
  zone                   = var.zone
  subnet_id              = var.subnet_id
  security_group_ids     = var.security_group_ids

  platform_id            = "standard-v3"
  instance_cores         = 2
  instance_core_fraction = 20
  instance_mem_gb        = 2
  disk_type              = "network-hdd"
  disk_size_gb           = 10
  image_min_disk_size_gb = 10

  use_ipv4_nat = true
  ssh_username = "ubuntu"
  ssh_timeout  = "5m"

  labels      = local.lab_labels
  disk_labels = local.lab_labels

  image_name   = "cloudlab13-${formatdate("YYYYMMDD-hhmmss", timestamp())}"
  image_family = "cloudlab13"
  image_labels = local.lab_labels
}

build {
  sources = ["source.yandex.cloudlab"]

  provisioner "ansible" {
    playbook_file = "${path.root}/ansible/build.yml"
    use_proxy     = false
  }

  provisioner "shell" {
    inline = [
      "sudo cloud-init clean --logs --machine-id",
      "sudo rm -f /etc/ssh/ssh_host_*_key /etc/ssh/ssh_host_*_key.pub",
      "sudo rm -f /home/ubuntu/.ssh/authorized_keys /root/.ssh/authorized_keys"
    ]
  }
}
