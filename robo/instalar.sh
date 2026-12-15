#!/bin/bash
# ▶️ Opex Play — instala o robô do WhatsApp num servidor Ubuntu 22.04/24.04 (2 GB de RAM ou mais).
# Rodar como root:  curl -fsSL https://marquesestevam10-eng.github.io/confereos-dados/robo/instalar.sh | bash
set -e
B=/opt/opex; URL=https://marquesestevam10-eng.github.io/confereos-dados/robo
echo; echo "▶️  OPEX PLAY — instalação do robô do WhatsApp"; echo
pergunta() { local v; read -r -p "$1" v </dev/tty; echo "$v"; }
if [ -f $B/opex.env ] && [ "${REINSTALAR:-}" != "1" ]; then echo "Já instalado. Para trocar os dados da Meta: nano $B/opex.env && systemctl restart opex"; echo "(ou rode de novo com REINSTALAR=1)"; exit 0; fi
COD=$(pergunta "1/4 Código de instalação (o Claude passou): ")
curl -fsSL $URL/chave.enc -o /tmp/chave.enc
GH=$(openssl enc -d -aes-256-cbc -pbkdf2 -iter 300000 -md sha256 -a -A -in /tmp/chave.enc -pass pass:"$COD" 2>/dev/null) || { echo "❌ Código errado."; exit 1; }
MT=$(pergunta "2/4 Token permanente da Meta (System user → Generate token): ")
MT=$(echo "$MT" | tr -d "[:space:]")
[ ${#MT} -gt 50 ] || { echo "❌ Token curto demais — cole o token inteiro (começa com EAA)."; exit 1; }
PID=$(pergunta "3/4 Phone number ID (WhatsApp → API Setup) — só Enter = número de teste 1486753324523864: ")
PID=${PID:-1486753324523864}
PID=$(echo "$PID" | tr -dc 0-9)
SEC=$(pergunta "4/4 App secret (App settings → Basic) — ou só Enter para pular: ")
echo; echo "⏳ Instalando (uns 10 minutos)…"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq git python3-venv python3-pip ffmpeg fonts-dejavu-core curl ufw >/dev/null
if ! apt-get install -y -qq caddy >/dev/null 2>&1; then
  apt-get install -y -qq debian-keyring debian-archive-keyring apt-transport-https gnupg >/dev/null
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' > /etc/apt/sources.list.d/caddy-stable.list
  apt-get update -qq && apt-get install -y -qq caddy >/dev/null
fi
mkdir -p $B && cd $B
[ -d dados/.git ] || git clone -q "https://x-access-token:$GH@github.com/marquesestevam10-eng/triagemos-dados.git" dados
git -C dados config user.name "Robo Opex Play"; git -C dados config user.email "robo@opexplay.local"; git -C dados config pull.rebase true
[ -d venv ] || python3 -m venv venv
venv/bin/pip install -q --upgrade pip
venv/bin/pip install -q playwright faster-whisper pillow
venv/bin/playwright install --with-deps chromium >/dev/null
echo "⏳ Baixando o modelo de voz (português)…"
venv/bin/python -c "from faster_whisper import WhisperModel; WhisperModel('small', device='cpu', compute_type='int8')" >/dev/null 2>&1 || true
IP=$(curl -fsS https://api.ipify.org); HOST="$(echo $IP | tr . -).sslip.io"
VER="opex$(openssl rand -hex 6)"
cat > $B/opex.env <<EOF
META_TOKEN=$MT
META_PHONE_ID=$PID
META_VERIFY=$VER
META_APP_SECRET=$SEC
META_TEMPLATE=aviso_opex
DADOS=$B/dados
OPEX_APP=$B/dados/ferramentas/ui/app.html
OPEX_BASE=$B
WHISPER_MODELO=small
SO_LOCAL=1
PORTA=8080
TZ=America/Maceio
EOF
chmod 600 $B/opex.env
cat > /etc/systemd/system/opex.service <<EOF
[Unit]
Description=Opex Play - robo do WhatsApp
After=network-online.target
[Service]
EnvironmentFile=$B/opex.env
WorkingDirectory=$B
ExecStart=$B/venv/bin/python $B/dados/robo/servidor.py
Restart=always
RestartSec=5
[Install]
WantedBy=multi-user.target
EOF
cat > /etc/caddy/Caddyfile <<EOF
$HOST {
  reverse_proxy 127.0.0.1:8080
}
EOF
ufw allow 22/tcp >/dev/null; ufw allow 80/tcp >/dev/null; ufw allow 443/tcp >/dev/null; yes | ufw enable >/dev/null || true
systemctl daemon-reload; systemctl enable --now opex >/dev/null; systemctl restart caddy
sleep 8
echo; echo "✅ PRONTO! Cole isto na Meta (WhatsApp → Configuration → Webhook → Edit):"; echo
echo "   Callback URL:  https://$HOST/webhook"
echo "   Verify token:  $VER"
echo; echo "Depois clique em Manage e ligue (Subscribe) o campo: messages"
echo "Conferir:  curl https://$HOST/saude      ·  ver o que está acontecendo:  journalctl -u opex -f"
