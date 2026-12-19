# Развертывание Nextcloud

Проект разворачивает Nextcloud 30.0.17 в Yandex Cloud для хранения файлов и доступа к ним через браузер.

- **Terraform** создаёт сеть, подсеть, группу безопасности и ВМ с Ubuntu 24.04 в зоне `ru-central1-d`. Он добавляет A-запись в существующую публичную DNS-зону, чтобы Nextcloud открывался по домену.
- **Ansible** подключается к облачной ВМ по SSH, настраивает Apache 2.4, PHP 8.3 и PostgreSQL 16, затем устанавливает Nextcloud через `occ`. Интерфейс доступен по HTTP через домен и публичный IPv4.

## Подготовка

### 1. Открыть проект и заполнить `terraform.tfvars`

```bash
cd ~/nextcloud-deployment
yc config get folder-id
nano terraform.tfvars
```

```hcl
folder_id           = "<ID из yc config get folder-id>"
zone                = "ru-central1-d"
student_number      = "27"
subnet_cidr         = "10.27.0.0/24"
ssh_public_key_path = "~/.ssh/id_ed25519.pub"
```

### 2. Инициализировать Terraform, получить токен и проверить state

```bash
terraform init
YC_TOKEN="$(yc iam create-token)" && export YC_TOKEN
terraform state list
```

### 3. Установить коллекции Ansible, указать SSH-ключ и ввести два случайных пароля

```bash
ansible-galaxy collection install -r ansible/requirements.yml
ssh_key="$HOME/.ssh/id_ed25519"

read -r -s -p 'Пароль PostgreSQL для Nextcloud: ' NEXTCLOUD_DB_PASSWORD
printf '\n'
read -r -s -p 'Пароль администратора Nextcloud: ' NEXTCLOUD_ADMIN_PASSWORD
printf '\n'
export NEXTCLOUD_DB_PASSWORD NEXTCLOUD_ADMIN_PASSWORD
```

## Развёртывание

### 4. Проверить параметры и план

```bash
cat terraform.tfvars
terraform validate
terraform plan
```

### 5. Создать ресурсы

```bash
terraform apply
```

### 6. Создать инвентарь и установить Nextcloud

```bash
vm_ip="$(terraform output -raw vm_public_ip)" &&
domain="$(terraform output -raw nextcloud_domain)" &&
printf '[nextcloud]\ncloud ansible_host=%s ansible_user=ubuntu nextcloud_domain=%s\n' \
  "$vm_ip" "$domain" > ansible/inventory.ini

cat ansible/inventory.ini
ansible-playbook -i ansible/inventory.ini ansible/playbook.yml --private-key "$ssh_key"
```

## Проверка

### 7. Проверить IP в DNS и HTTP по домену и IP

```bash
dig +short "$domain"

zone_domain="${domain#files.}"
yc dns zone list-records "ru-iticl-${zone_domain%.itiscl.ru}" \
  --folder-id "$(yc config get folder-id)" \
  --record-name "$domain."

curl -sSI "http://$domain/" | head -n 1
curl -sSI "http://$vm_ip/" | head -n 1
```

### 8. Открыть выведенный URL в браузере

```bash
printf 'http://%s/\n' "$domain"
```

### 9. Подключиться к облачной ВМ

```bash
ssh -i "$ssh_key" "ubuntu@$vm_ip"
```

### 10. Проверить каталоги, Apache и PostgreSQL на облачной ВМ

```bash
ls -ld /var/www/nextcloud /var/www/nextcloud-data
cat /etc/apache2/sites-available/nextcloud.conf
sudo -u postgres psql -d postgres -c '\l nextcloud'
exit
```

### 11. Повторить запуск на уже настроенной ВМ

```bash
ansible-playbook -i ansible/inventory.ini ansible/playbook.yml --private-key "$ssh_key"
```

## Удаление

### 12. Удалить ресурсы

```bash
terraform destroy
terraform state list
```
