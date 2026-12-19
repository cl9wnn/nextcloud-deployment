variable "folder_id" {
  description = "ID каталога Yandex Cloud с публичной DNS-зоной студента."
  type        = string
  nullable    = false
}

variable "zone" {
  description = "Зона доступности для виртуальной машины и подсети."
  type        = string
  nullable    = false
}

variable "student_number" {
  description = "Две цифры NN из учебного домена vvotNN.itiscl.ru."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[0-9]{2}$", var.student_number))
    error_message = "Укажите две цифры NN строкой, сохранив ведущий ноль."
  }
}

variable "subnet_cidr" {
  description = "Свободный частный IPv4 CIDR /24 в каталоге."
  type        = string
  nullable    = false

  validation {
    condition = (
      try(cidrnetmask(var.subnet_cidr), "") == "255.255.255.0" &&
      can(regex("^(10\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.|192\\.168\\.)", var.subnet_cidr))
    )
    error_message = "Укажите подсеть /24 из частного диапазона 10.0.0.0/8, 172.16.0.0/12 или 192.168.0.0/16."
  }
}

variable "ssh_public_key_path" {
  description = "Путь к файлу открытого SSH-ключа пользователя ubuntu."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^(ssh-|ecdsa-|sk-)", trimspace(file(pathexpand(var.ssh_public_key_path)))))
    error_message = "Укажите путь к существующему файлу публичного SSH-ключа в формате OpenSSH."
  }
}
