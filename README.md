# Практическая работа № 13. Packer и Ansible

Платформа — Yandex Compute Cloud. Packer собирает один образ Ubuntu 24.04 LTS. Роль Ansible устанавливает Flask, Gunicorn и Nginx и копирует конфигурации. Второй playbook создаёт ВМ из готового образа и запускает службы. Nginx принимает HTTP на порту 80 и проксирует запросы к Flask на `127.0.0.1:8000`.

## Подготовка

Понадобятся Packer 1.16.2, Ansible, `yc`, `jq` и пара SSH-ключей. В профиле `default` выберите нужный каталог. Пример использует подсеть `default-ru-central1-a`.

```bash
export PKR_VAR_folder_id="$(yc config get folder-id --profile default)"
subnet=$(yc vpc subnet get default-ru-central1-a --profile default --format json)
export PKR_VAR_subnet_id="$(jq -er '.id' <<< "$subnet")"
export PKR_VAR_zone="$(jq -er '.zone_id' <<< "$subnet")"
network_id=$(jq -er '.network_id' <<< "$subnet")

# Выполняется один раз для данной сети
ssh_ipv4=$(curl -4fsS --max-time 10 https://ifconfig.me/ip)
yc vpc security-group create --profile default --name cloudlab13-sg \
  --network-id "$network_id" --labels lab=cloudlab13 \
  --rule "direction=ingress,protocol=tcp,port=22,v4-cidrs=[$ssh_ipv4/32]" \
  --rule 'direction=ingress,protocol=tcp,port=80,v4-cidrs=[0.0.0.0/0]' \
  --rule 'direction=egress,protocol=any,port=any,v4-cidrs=[0.0.0.0/0]'

export LAB13_SECURITY_GROUP_ID="$(yc vpc security-group get cloudlab13-sg \
  --profile default --format json | jq -er '.id')"
export PKR_VAR_security_group_ids="$(printf '["%s"]' "$LAB13_SECURITY_GROUP_ID")"
```

## Сборка и развёртывание

```bash
packer init .
packer validate .
lab13_token=$(yc iam create-token --profile default)
YC_TOKEN="$lab13_token" packer build .
unset lab13_token

export LAB13_IMAGE_ID='<ID образа из вывода Packer>'
export LAB13_SSH_KEY_PATH="$HOME/.ssh/id_ed25519"
ansible-playbook -i ansible/inventory.yml ansible/deploy.yml
```

ID образа из проверочного запуска — `fd8lnmcful2df77oraah`. При новой сборке используйте ID из её вывода.

## Проверка

Подставьте URL из вывода playbook. Ожидается HTTP 200 и страница **Cloud Lab 13**. Сверьте ID образа с `source_image_id` загрузочного диска, а после повторного запуска — ID ВМ и количество машин.

```bash
lab13_url='http://<IPv4 ВМ>/'
curl -i "$lab13_url"
yc compute instance restart cloudlab13-app --profile default
curl -fi --retry 8 --retry-connrefused "$lab13_url"
ansible-playbook -i ansible/inventory.yml ansible/deploy.yml
```

## Результаты

Проверка выполнена 11 декабря 2026 года в зоне `ru-central1-a`. ВМ `cloudlab13-app` получила 2 vCPU, 2 ГБ RAM и загрузочный диск 10 ГБ.

- Packer собрал образ `fd8lnmcful2df77oraah`. Ansible завершил настройку с `failed=0`. [Сборка образа](evidence/packer-build.log)
- ВМ `fhmqki03abd0mfss88uj` создана из этого образа. Публичный Nginx вернул HTTP 200 и страницу **Cloud Lab 13**. [Первый запуск](evidence/verification.log)
- После перезагрузки обе службы были `enabled` и `active`, HTTP снова вернул 200. Повторный запуск Ansible завершился с `changed=0`. В каталоге осталась одна ВМ работы с прежним ID. [Проверки](evidence/verification.log)
