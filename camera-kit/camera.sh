#!/data/data/com.termux/files/usr/bin/bash
# Retransmissor da câmera para o Android (Termux).
#
# Câmera (RTSP, rede local) -> go2rtc (converte para HLS) -> Cloudflare Tunnel
# -> https://camera.fabiohcnobre.dev.br -> página https://fabiohcnobre.dev.br/camera
#
# Uso:
#   bash camera.sh setup          instala tudo, pede os dados e liga
#   bash camera.sh start|stop     liga / desliga
#   bash camera.sh status         mostra se está rodando e testa o vídeo
#   bash camera.sh logs           últimas linhas dos logs
#   bash camera.sh transport udp  troca o transporte RTSP (tcp|udp) e reinicia
#
# Este arquivo NÃO contém senha nem token: eles ficam só no Android, em
# ~/camera/camera.env (permissão 600).

set -euo pipefail

DIR="$HOME/camera"
ENV_FILE="$DIR/camera.env"
CONF="$DIR/go2rtc.yaml"
BIN="$DIR/go2rtc"
BOOT="$HOME/.termux/boot/camera.sh"
SELF="$DIR/camera.sh"

say()  { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mERRO:\033[0m %s\n' "$*" >&2; exit 1; }

# Codifica caracteres que quebrariam a URL rtsp:// (ex.: @ : / # ? % na senha).
urlenc() {
  local s="$1" out="" c i
  for (( i=0; i<${#s}; i++ )); do
    c="${s:i:1}"
    case "$c" in
      [a-zA-Z0-9.~_-]) out+="$c" ;;
      *) out+=$(printf '%%%02X' "'$c") ;;
    esac
  done
  printf '%s' "$out"
}

ask() { # ask VAR "Pergunta" "padrão"
  local __v="$1" __q="$2" __d="${3:-}" __a
  read -r -p "$__q${__d:+ [$__d]}: " __a
  printf -v "$__v" '%s' "${__a:-$__d}"
}

ask_secret() { # ask_secret VAR "Pergunta"
  local __v="$1" __q="$2" __a
  read -r -s -p "$__q: " __a; echo
  [ -n "$__a" ] || die "valor vazio"
  printf -v "$__v" '%s' "$__a"
}

load_env() {
  [ -f "$ENV_FILE" ] || die "não configurado ainda. Rode: bash camera.sh setup"
  # shellcheck disable=SC1090
  . "$ENV_FILE"
}

save_env() {
  umask 077
  local v
  : > "$ENV_FILE"
  for v in CAM_IP CAM_PORT CAM_USER CAM_PASS CAM_PATH CAM_TRANSPORT TUNNEL_TOKEN; do
    printf '%s=%q\n' "$v" "${!v}" >> "$ENV_FILE"   # %q protege aspas e símbolos
  done
  chmod 600 "$ENV_FILE"
}

write_config() {
  local url src
  url="rtsp://$(urlenc "$CAM_USER"):$(urlenc "$CAM_PASS")@$CAM_IP:$CAM_PORT/$CAM_PATH"
  if [ "$CAM_TRANSPORT" = "udp" ]; then
    # Algumas câmeras (ex.: as que usam /onvif1) só mandam vídeo por UDP:
    # o ffmpeg puxa por UDP e o go2rtc só repassa, sem recodificar.
    src="ffmpeg:$url#video=copy#input=rtsp/udp"
  else
    src="$url"
  fi
  umask 077
  cat > "$CONF" <<EOF
# Gerado por camera.sh — não edite à mão, rode "bash camera.sh setup" de novo.
api:
  # Só o próprio Android acessa; a internet chega pelo Cloudflare Tunnel.
  listen: "127.0.0.1:1984"
  # A página em fabiohcnobre.dev.br busca o vídeo em outro subdomínio.
  origin: "*"
  # Só as rotas de vídeo HLS existem. Painel, configuração e API de
  # administração ficam desligados (eles permitiriam rodar comandos no celular).
  allow_paths:
    - /api/stream.m3u8
    - /api/hls/playlist.m3u8
    - /api/hls/segment.ts
    - /api/hls/init.mp4
    - /api/hls/segment.m4s

rtsp:
  listen: ""

webrtc:
  listen: ""

streams:
  camera: "$src"

log:
  level: info
EOF
  chmod 600 "$CONF"
}

install_deps() {
  say "Instalando pacotes do Termux (cloudflared, ffmpeg, curl, procps)…"
  pkg update -y
  pkg install -y cloudflared ffmpeg curl procps

  local arch asset
  arch="$(uname -m)"
  case "$arch" in
    aarch64|arm64)        asset=go2rtc_linux_arm64 ;;
    armv7l|armv8l|arm*)   asset=go2rtc_linux_arm ;;
    x86_64)               asset=go2rtc_linux_amd64 ;;
    *) die "arquitetura não suportada: $arch" ;;
  esac
  say "Baixando go2rtc ($asset)…"
  local tmp; tmp="$(mktemp -d)"
  curl -fL --retry 3 -o "$tmp/go2rtc.tar.gz" \
    "https://github.com/AlexxIT/go2rtc/releases/latest/download/$asset.tar.gz"
  tar -xzf "$tmp/go2rtc.tar.gz" -C "$tmp"
  mv -f "$tmp/go2rtc" "$BIN"
  chmod 700 "$BIN"
  rm -rf "$tmp"
  "$BIN" -version || true
}

install_boot() {
  mkdir -p "$(dirname "$BOOT")"
  cat > "$BOOT" <<EOF
#!/data/data/com.termux/files/usr/bin/bash
# Liga a câmera quando o Android inicia (precisa do app Termux:Boot).
termux-wake-lock
sleep 20   # espera o Wi-Fi conectar
bash "$SELF" start
EOF
  chmod 700 "$BOOT"
}

trim_log() { # mantém os logs pequenos
  local f="$1"
  if [ -f "$f" ] && [ "$(stat -c %s "$f")" -gt 5000000 ]; then
    tail -c 1000000 "$f" > "$f.tmp" && mv -f "$f.tmp" "$f"
  fi
}

# Roda um comando para sempre, reiniciando se cair.
supervise() { # supervise NOME comando…
  local name="$1"; shift
  local log="$DIR/$name.log"
  trim_log "$log"
  nohup bash -c '
    log="$1"; shift
    while true; do
      "$@" >>"$log" 2>&1 || true
      echo "$(date "+%F %T") processo saiu, reiniciando em 5s" >>"$log"
      sleep 5
    done' _ "$log" "$@" >/dev/null 2>&1 &
  echo $! > "$DIR/$name.pid"
}

stop_all() {
  local name pid
  for name in go2rtc tunnel; do
    if [ -f "$DIR/$name.pid" ]; then
      pid="$(cat "$DIR/$name.pid")"
      kill "$pid" 2>/dev/null || true
      rm -f "$DIR/$name.pid"
    fi
  done
  pkill -f "$BIN -config" 2>/dev/null || true
  pkill -f "cloudflared tunnel" 2>/dev/null || true
}

start_all() {
  load_env
  [ -x "$BIN" ] || die "go2rtc não instalado. Rode: bash camera.sh setup"
  write_config
  stop_all
  termux-wake-lock 2>/dev/null || true
  supervise go2rtc "$BIN" -config "$CONF"
  # O token vai por variável de ambiente para não aparecer na lista de processos.
  export TUNNEL_TOKEN
  supervise tunnel cloudflared tunnel --no-autoupdate run
  say "Ligado. Logs: bash camera.sh logs"
}

status() {
  local name pid
  for name in go2rtc tunnel; do
    pid="$(cat "$DIR/$name.pid" 2>/dev/null || true)"
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      echo "$name: rodando"
    else
      echo "$name: PARADO"
    fi
  done
  echo -n "vídeo local (HLS): "
  if curl -fs -m 20 -o /dev/null "http://127.0.0.1:1984/api/stream.m3u8?src=camera&mp4"; then
    echo "OK"
  else
    echo "FALHOU — veja: bash camera.sh logs"
  fi
}

setup() {
  mkdir -p "$DIR"
  chmod 700 "$DIR"
  # Guarda uma cópia deste script em ~/camera para o boot usar.
  if [ "$(realpath "$0")" != "$(realpath -m "$SELF")" ]; then
    cp -f "$0" "$SELF"
    chmod 700 "$SELF"
  fi

  install_deps

  say "Dados da câmera"
  ask CAM_IP   "IP da câmera"   "192.168.1.131"
  ask CAM_PORT "Porta RTSP"     "554"
  ask CAM_USER "Usuário"        "admin"
  ask_secret CAM_PASS "Senha da câmera (não aparece ao digitar)"
  ask CAM_PATH "Caminho do vídeo (onvif1 = alta, onvif2 = baixa resolução)" "onvif1"
  ask CAM_TRANSPORT "Transporte RTSP (tcp ou udp)" "tcp"
  case "$CAM_TRANSPORT" in tcp|udp) ;; *) die "use tcp ou udp" ;; esac

  say "Cloudflare Tunnel"
  echo "Cole o token do túnel (o texto longo depois de --token, no painel da Cloudflare)."
  ask_secret TUNNEL_TOKEN "Token"

  save_env
  install_boot
  start_all

  say "Testando o vídeo (pode levar uns segundos)…"
  sleep 8
  status
  cat <<'EOF'

Pronto. Se o "vídeo local" deu FALHOU, tente:
  bash ~/camera/camera.sh transport udp
EOF
}

cmd="${1:-help}"
case "$cmd" in
  setup)     setup ;;
  start)     start_all ;;
  stop)      stop_all; say "Desligado." ;;
  restart)   start_all ;;
  status)    status ;;
  logs)      tail -n 40 "$DIR/go2rtc.log" "$DIR/tunnel.log" 2>/dev/null || true ;;
  transport)
    load_env
    case "${2:-}" in tcp|udp) CAM_TRANSPORT="$2" ;; *) die "use: transport tcp|udp" ;; esac
    save_env; start_all; sleep 8; status ;;
  *) sed -n '2,16p' "$0" ;;
esac
