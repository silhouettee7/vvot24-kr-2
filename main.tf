terraform {
  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = "~> 0.140.0"
    }
  }
}

locals {
  folder_id = ""
  zone      = "ru-central1-d"
  prefix    = ""
  dns_zone  = ""
  domain    = ""
  pub-key   = ""
  cidr      = "10.24.202.0/24"
}

provider "yandex" {
  folder_id = local.folder_id
  zone      = local.zone
}

data "yandex_dns_zone" "student" {
  name = local.dns_zone
}

data "yandex_compute_image" "ubuntu" {
  family    = "ubuntu-2404-lts"
  folder_id = "standard-images"
}

resource "yandex_vpc_network" "net" {
  name = "${local.prefix}-net"
}

resource "yandex_vpc_subnet" "subnet" {
  name           = "${local.prefix}-subnet"
  network_id     = yandex_vpc_network.net.id
  zone           = local.zone
  v4_cidr_blocks = [local.cidr]
}

resource "yandex_vpc_security_group" "sg" {
  name       = "${local.prefix}-sg"
  network_id = yandex_vpc_network.net.id
  dynamic "ingress" {
    for_each = [22, 80]
    content {
      protocol       = "TCP"
      port           = ingress.value
      v4_cidr_blocks = ["0.0.0.0/0"]
    }
  }
  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_compute_instance" "vm" {
  name        = "${local.prefix}-nextcloud"
  zone        = local.zone
  platform_id = "standard-v3"
  resources {
    cores         = 4
    core_fraction = 100
    memory        = 8
  }
  scheduling_policy {
    preemptible = true
  }
  boot_disk {
    initialize_params {
      name     = "${local.prefix}-disk"
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 20
      type     = "network-ssd"
    }
  }
  network_interface {
    subnet_id          = yandex_vpc_subnet.subnet.id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.sg.id]
  }
  metadata = {
    ssh-keys = "ubuntu:${trimspace(file(pathexpand(local.pub-key)))}"
  }
  lifecycle {
    ignore_changes = [boot_disk[0].initialize_params[0].image_id]
  }
}

resource "yandex_dns_recordset" "files" {
  zone_id = data.yandex_dns_zone.student.id
  name    = "${local.domain}."
  type    = "A"
  ttl     = 600
  data    = [yandex_compute_instance.vm.network_interface[0].nat_ip_address]
}

output "vm_public_ip" {
  value = yandex_compute_instance.vm.network_interface[0].nat_ip_address
}
output "domain" {
  value = local.domain
}
