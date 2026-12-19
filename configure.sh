#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
ip=$(terraform output -raw vm_public_ip)
domain=$(terraform output -raw domain)
printf '[nextcloud]\n%s nc_domain=%s\n' "$ip" "$domain" > inventory.ini
exec ansible-playbook -i inventory.ini --private-key "${KR2_KEY:-$HOME/.ssh/kr2}" \
  --ssh-common-args="-o StrictHostKeyChecking=accept-new" playbook.yml
