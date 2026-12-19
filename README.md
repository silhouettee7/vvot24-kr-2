# КР № 2 — Nextcloud 30.0.16 в Yandex Cloud

## Перед первым запуском

Для запуска необходимы:

- Linux (Ubuntu 24.04) или WSL2 с Ubuntu.
- Установленный и настроенный Yandex Cloud CLI (yc).
- Установленный Terraform с настроенным доступом
  к провайдеру Yandex Cloud.
- Существующая публичная DNS-зона в Yandex Cloud.

Все команды выполняются из корневого каталога проекта.

### Установка зависимостей (если не установлены)

```bash
sudo apt update
sudo apt install -y python3 python3-venv openssh-client openssl curl dnsutils
```

### Установка Ansible (в локальном окружении)

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install 'ansible==10.7.0'
```

### Создание SSH-ключей

Если подходящей пары SSH-ключей ещё нет:

```bash
mkdir -p ~/.ssh
ssh-keygen -t ed25519 -f ~/.ssh/kr2
```

При использовании собственной пары ключей необходимо
указать путь к публичному ключу в main.tf и путь
к приватному ключу через переменную окружения KR2_KEY.

~~~bash
export KR2_KEY="$HOME/.ssh/"
~~~

### Где менять параметры

В начале [main.tf](main.tf) в блоке locals:

| Параметр | Назначение и текущее значение |
|---|---|
| folder_id | ID каталога из локального профиля |
| zone | Зона ВМ и подсети: ru-central1-d |
| prefix | Префикс имён ресурсов: vvotNN |
| dns_zone | Имя существующего ресурса Cloud DNS: сверить с колонкой NAME в yc dns zone list. |
| domain | Адрес сайта: files.vvotNN.itiscl.ru |
| pub-key | Путь к публичному ключу |
| cidr | Частная подсеть 10.24.202.0/24. |

## Первый запуск

~~~bash
source .venv/bin/activate
export YC_TOKEN="$(yc iam create-token)"
terraform init
terraform validate
terraform plan
terraform apply
~~~

Один раз сгенерировать два разных случайных пароля (посмотреть локально можно через printenv NC_ADMIN_PASSWORD и printenv NC_DB_PASSWORD).

~~~bash
export NC_DB_PASSWORD="$(openssl rand -hex 24)"
export NC_ADMIN_PASSWORD="$(openssl rand -hex 24)"
bash configure.sh
~~~

Скрипт ждёт SSH до пяти минут. После успешного запуска открыть http://files.vvot24.itiscl.ru/ и войти как **admin** с NC_ADMIN_PASSWORD. Для проверки загрузить тестовый файл.

~~~bash
ip=$(terraform output -raw vm_public_ip)
echo "$ip"
dig +short files.vvotNN.itiscl.ru
yc dns zone list-records DNS_ZONE
curl -sI http://files.vvotNN.itiscl.ru/
curl -sI "http://$ip/"
~~~

DNS_ZONE -  Имя существующего ресурса Cloud DNS

NN - номер каталога

Проверка на сервере:

~~~bash
ssh -i "${KR2_KEY:-$HOME/.ssh/kr2}" "ubuntu@$ip"
sudo ls -ld /var/www/nextcloud /var/www/nextcloud-data
sudo ls -la /var/www/nextcloud
sudo cat /etc/apache2/sites-enabled/nextcloud.conf
sudo apache2ctl -S
sudo -u postgres psql -d nextcloud -c '\dt' | head
sudo -u www-data php /var/www/nextcloud/occ status
sudo -u www-data php /var/www/nextcloud/occ config:system:get trusted_domains
exit
~~~

## Повторный запуск

~~~bash
source .venv/bin/activate
export YC_TOKEN="$(yc iam create-token)"
read -rsp 'Пароль БД: ' NC_DB_PASSWORD; echo
read -rsp 'Пароль admin: ' NC_ADMIN_PASSWORD; echo
export NC_DB_PASSWORD NC_ADMIN_PASSWORD
terraform apply
bash configure.sh
~~~

## Удаление

~~~bash
export YC_TOKEN="$(yc iam create-token)"
terraform plan -destroy
terraform destroy
~~~
