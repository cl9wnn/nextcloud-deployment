terraform {
  required_version = ">= 1.2"

  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = "~> 0.266.0"
    }
  }
}

locals {
  folder_id       = var.folder_id
  zone            = var.zone
  prefix          = local.dns_zone_name
  domain          = "files.${local.dns_zone_domain}"
  pub-key         = var.ssh_public_key_path
  dns_zone_name   = "vvot${var.student_number}"
  dns_zone_domain = "${local.dns_zone_name}.itiscl.ru"
}

# Провайдер получает IAM-токен из YC_TOKEN.
provider "yandex" {
  folder_id = local.folder_id
  zone      = local.zone
}

data "yandex_compute_image" "ubuntu" {
  family = "ubuntu-2404-lts"
}

data "yandex_dns_zone" "student" {
  name      = local.dns_zone_name
  folder_id = local.folder_id

  lifecycle {
    postcondition {
      condition     = self.public && self.zone == "${local.dns_zone_domain}."
      error_message = "Зона ${local.dns_zone_name} должна быть публичной и обслуживать ${local.dns_zone_domain}."
    }
  }
}

resource "yandex_vpc_network" "nextcloud" {
  name = "${local.prefix}-network"
}

resource "yandex_vpc_subnet" "nextcloud" {
  name           = "${local.prefix}-subnet"
  zone           = local.zone
  network_id     = yandex_vpc_network.nextcloud.id
  v4_cidr_blocks = [var.subnet_cidr]
}

resource "yandex_vpc_security_group" "nextcloud" {
  name       = "${local.prefix}-sg"
  network_id = yandex_vpc_network.nextcloud.id

  ingress {
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    protocol       = "ANY"
    from_port      = 0
    to_port        = 65535
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_compute_instance" "nextcloud" {
  name        = "${local.prefix}-vm"
  zone        = local.zone
  platform_id = "standard-v3"

  resources {
    cores         = 4
    memory        = 8
    core_fraction = 100
  }

  scheduling_policy {
    preemptible = true
  }

  boot_disk {
    auto_delete = true

    initialize_params {
      name     = "${local.prefix}-boot"
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-ssd"
      size     = 20
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.nextcloud.id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.nextcloud.id]
  }

  metadata = {
    ssh-keys = "ubuntu:${trimspace(file(pathexpand(local.pub-key)))}"
  }

  lifecycle {
    # Обновление образа в семействе применяется при создании следующей ВМ.
    ignore_changes = [boot_disk[0].initialize_params[0].image_id]
  }
}

resource "yandex_dns_recordset" "nextcloud" {
  zone_id = data.yandex_dns_zone.student.id
  name    = "${local.domain}."
  type    = "A"
  ttl     = 600
  data    = [yandex_compute_instance.nextcloud.network_interface[0].nat_ip_address]
}

output "vm_public_ip" {
  description = "Публичный IPv4-адрес виртуальной машины Nextcloud."
  value       = yandex_compute_instance.nextcloud.network_interface[0].nat_ip_address
}

output "nextcloud_domain" {
  description = "Домен Nextcloud для инвентаря Ansible."
  value       = local.domain
}
