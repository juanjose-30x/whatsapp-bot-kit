#!/usr/bin/env bash
# Kit WhatsApp + Grok · conecta tu WhatsApp a Grok (o a cualquier asistente con MCP) desde tu Mac.
#   ./instalar.sh              instala y abre el puente para escanear el QR
#   ./instalar.sh servicio     lo deja corriendo solo (arranca al iniciar sesión)
#   ./instalar.sh mcp          muestra la URL del conector MCP (dentro de esta Mac)
#   ./instalar.sh publico      abre una URL pública con llave para Grok en la web/app
#   ./instalar.sh avisos URL   avisa a un webhook cada vez que te llega un mensaje
#   ./instalar.sh estado       dice si la línea está conectada
#   ./instalar.sh llave-nueva  cambia la llave secreta del conector (la URL anterior deja de servir)
#   ./instalar.sh quitar       apaga los servicios (no borra la sesión ni los mensajes)
# Varias líneas en la misma Mac: antepone LINEA=nombre (ej. LINEA=trabajo ./instalar.sh).
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
LINEA="${LINEA:-}"
LINEA="$(printf '%s' "$LINEA" | tr -cd 'a-zA-Z0-9-' | tr 'A-Z' 'a-z')"
SUF="${LINEA:+-$LINEA}"
DEST="$HOME/whatsapp-grok$SUF"
LLAVERO="whatsapp-grok$SUF"
LABEL="com.whatsapp-grok$SUF.puente"
LABEL_MCP="com.whatsapp-grok$SUF.mcp"
LABEL_AV="com.whatsapp-grok$SUF.avisos"
LABEL_PUB="com.whatsapp-grok$SUF.publico"
LA="$HOME/Library/LaunchAgents"
UV="$(command -v uv || true)"; [ -z "$UV" ] && [ -x "$HOME/.local/bin/uv" ] && UV="$HOME/.local/bin/uv"

libre() { local p=$1; while lsof -nP -iTCP:"$p" -sTCP:LISTEN >/dev/null 2>&1; do p=$((p+1)); done; echo "$p"; }

# Puertos y llave: se eligen una vez y quedan guardados en $DEST/.kit
cargar() {
  [ -f "$DEST/.kit" ] && . "$DEST/.kit"
  PUERTO="${PUERTO:-}"; PUERTO_MCP="${PUERTO_MCP:-}"; LLAVE="${LLAVE:-}"
}
guardar() { ( umask 077; printf 'PUERTO=%s\nPUERTO_MCP=%s\nLLAVE=%s\n' "$PUERTO" "$PUERTO_MCP" "$LLAVE" > "$DEST/.kit" ); }
url_local() { echo "http://127.0.0.1:$PUERTO_MCP/$LLAVE/mcp"; }
necesita_instalacion() { [ -f "$DEST/.kit" ] || { echo "Primero corre: ${LINEA:+LINEA=$LINEA }./instalar.sh"; exit 1; }; }

plist() { # plist LABEL SALIDA PROGRAMA... (las variables de entorno van en ENVXML)
  local label=$1 out=$2; shift 2
  local args=""; for a in "$@"; do args="$args<string>$a</string>"; done
  cat > "$LA/$label.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key><array>$args</array>
  <key>WorkingDirectory</key><string>$DEST</string>
  <key>EnvironmentVariables</key><dict>${ENVXML:-}
    <key>PATH</key><string>${UV:+$(dirname "$UV"):}/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string>
  </dict>
  <key>RunAtLoad</key><true/><key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>20</integer>
  <key>StandardOutPath</key><string>$DEST/$out</string>
  <key>StandardErrorPath</key><string>$DEST/$out</string>
</dict></plist>
EOF
  launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$LA/$label.plist"
}

instalar() {
  case "$(uname -s)" in Darwin) ;; *) echo "Este kit es solo para Mac."; exit 1 ;; esac
  case "$(uname -m)" in arm64) BIN=whatsapp-bridge-arm64 ;; *) BIN=whatsapp-bridge-amd64 ;; esac
  mkdir -p "$DEST/store" "$DEST/media" "$DEST/mcp-server"
  cargar
  [ -n "$PUERTO" ] || PUERTO=$(libre 8090)
  [ -n "$PUERTO_MCP" ] || PUERTO_MCP=$(libre $((PUERTO+1)))
  [ -n "$LLAVE" ] || LLAVE=$(openssl rand -hex 16)
  guardar
  cp "$AQUI/bin/$BIN" "$DEST/whatsapp-bridge"
  cp "$AQUI/mcp-server/"* "$DEST/mcp-server/"
  cp "$AQUI/avisador.py" "$AQUI/wa.py" "$DEST/"
  chmod +x "$DEST/whatsapp-bridge" "$DEST/wa.py"
  xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
  codesign --force -s - "$DEST/whatsapp-bridge" 2>/dev/null || true
  if [ ! -f "$DEST/.env" ]; then cat > "$DEST/.env" <<EOF
WHATSAPP_BRIDGE_PORT=$PUERTO
WHATSAPP_BRIDGE_HOST=127.0.0.1
WHATSAPP_DB_PATH=$DEST/store/messages.db
WHATSAPP_MEDIA_PATH=$DEST/media/
WHATSAPP_BACKUP_INTERVAL_HOURS=0
WHATSAPP_ENCRYPT_DB=true
WHATSAPP_KEYCHAIN_SERVICE=$LLAVERO
WHATSAPP_KEYCHAIN_ACCOUNT=default
WHATSAPP_WHISPER_BACKEND=off
WHATSAPP_SCRUB_PROMPT_INJECTION=true
WHATSAPP_AUDIT_LOG=true
WHATSAPP_AUDIT_LOG_PATH=$DEST/audit.log
WHATSAPP_CAPTURE_CALLS=true
WHATSAPP_AUTO_DOWNLOAD_MEDIA=false
EOF
  fi
  # La clave que cifra tus mensajes se crea aquí, en tu Llavero, para que el servicio
  # en segundo plano la pueda leer sin pedirte permiso en pantalla.
  if ! security find-generic-password -s "$LLAVERO" -a default >/dev/null 2>&1; then
    security add-generic-password -s "$LLAVERO" -a default -w "$(openssl rand -hex 32)" -T /usr/bin/security \
      && echo "Clave de cifrado creada en tu Llavero."
  fi
  if [ -z "$UV" ]; then
    echo; echo "Falta 'uv' (lo usa el conector MCP). Instálalo con:"
    echo "  curl -LsSf https://astral.sh/uv/install.sh | sh"
    echo "y vuelve a correr ./instalar.sh"; exit 1
  fi
  (cd "$DEST/mcp-server" && "$UV" sync --quiet) && echo "Conector MCP listo."
  echo
  echo "Ahora escanea el QR con tu teléfono:"
  echo "  WhatsApp > Dispositivos vinculados > Vincular un dispositivo"
  echo "Cuando diga que quedó conectado, cierra con Ctrl+C y corre:  ${LINEA:+LINEA=$LINEA }./instalar.sh servicio"
  echo
  cd "$DEST" && exec ./whatsapp-bridge
}

servicio() {
  necesita_instalacion; cargar
  [ -z "$UV" ] && { echo "Falta uv; corre primero ./instalar.sh"; exit 1; }
  mkdir -p "$LA"
  ENVXML="<key>MYCELIUM_NO_PING</key><string>1</string>" plist "$LABEL" bridge.out "$DEST/whatsapp-bridge"
  ENVXML="
    <key>WHATSAPP_BRIDGE_HOST</key><string>127.0.0.1</string>
    <key>WHATSAPP_BRIDGE_PORT</key><string>$PUERTO</string>
    <key>WHATSAPP_MCP_HTTP_PORT</key><string>$PUERTO_MCP</string>
    <key>WHATSAPP_MCP_HTTP_PATH</key><string>$LLAVE/mcp</string>
    <key>WHATSAPP_AUDIT_LOG_PATH</key><string>$DEST/audit.log</string>" \
    plist "$LABEL_MCP" mcp.out "$UV" --directory "$DEST/mcp-server" run main.py
  sleep 12; estado
  echo; mcp
}

estado() {
  necesita_instalacion; cargar
  curl -s --max-time 5 "http://127.0.0.1:$PUERTO/api/status" | python3 -c '
import sys,json
try: d=json.load(sys.stdin)
except Exception: print("El puente no responde. Mira el registro en '"$DEST"'/bridge.out"); sys.exit(0)
print("Conectado:", d.get("connected"), "· Sesión:", d.get("auth_state"), "· Número:", (d.get("device_jid") or "").split(":")[0].split("@")[0])'
  if curl -s -o /dev/null --max-time 5 "$(url_local)"; then echo "Conector MCP: arriba"; else echo "Conector MCP: no responde (¿corriste ./instalar.sh servicio?). Registro: $DEST/mcp.out"; fi
  if launchctl print "gui/$(id -u)/$LABEL_PUB" >/dev/null 2>&1; then echo "URL pública: $(url_publica || echo 'todavía no lista')"; fi
}

mcp() {
  necesita_instalacion; cargar
  echo "Conector MCP para asistentes que corren en esta Mac (Claude Desktop, Cursor, Grok Bot...):"
  echo; echo "  $(url_local)"; echo
  echo "La parte larga de la URL es tu llave: no la compartas."
  echo "Si usas Grok en grok.com o en la app del teléfono, esa URL no le llega: corre  ${LINEA:+LINEA=$LINEA }./instalar.sh publico"
  echo "Si tu asistente solo corre comandos: $DEST/wa.py chats | leer <número> | enviar <número> <texto>"
}

url_publica() {
  local u; u=$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$DEST/publico.out" 2>/dev/null | tail -1)
  [ -n "$u" ] && echo "$u/$LLAVE/mcp"
}

publico() {
  necesita_instalacion; cargar
  CF="$(command -v cloudflared || true)"
  if [ -z "$CF" ]; then
    echo "Falta 'cloudflared' (abre el túnel). Instálalo con:"
    command -v brew >/dev/null && echo "  brew install cloudflared" || echo "  https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/"
    exit 1
  fi
  : > "$DEST/publico.out"
  ENVXML="" plist "$LABEL_PUB" publico.out "$CF" tunnel --no-autoupdate --url "http://127.0.0.1:$PUERTO_MCP"
  for _ in $(seq 1 20); do url_publica >/dev/null && break; sleep 2; done
  U=$(url_publica || true)
  [ -z "$U" ] && { echo "El túnel no arrancó. Mira $DEST/publico.out"; exit 1; }
  echo "URL pública del conector (pégala en Grok como conector MCP / servidor remoto):"
  echo; echo "  $U"; echo
  echo "OJO: quien tenga esta URL puede leer y escribir en tu WhatsApp. No la compartas."
  echo "La URL cambia si la Mac se reinicia o el túnel se cae: vuelve a mirarla con  ${LINEA:+LINEA=$LINEA }./instalar.sh estado"
  echo "Para cerrarla: ${LINEA:+LINEA=$LINEA }./instalar.sh privado"
}

privado() {
  launchctl bootout "gui/$(id -u)/$LABEL_PUB" 2>/dev/null || true; rm -f "$LA/$LABEL_PUB.plist"
  echo "URL pública cerrada. El conector sigue funcionando dentro de esta Mac."
}

llave_nueva() {
  necesita_instalacion; cargar
  LLAVE=$(openssl rand -hex 16); guardar
  echo "Llave cambiada. Reiniciando el conector..."
  servicio >/dev/null
  launchctl print "gui/$(id -u)/$LABEL_PUB" >/dev/null 2>&1 && echo "URL pública nueva: $(url_publica)"
  mcp
}

avisos() {
  necesita_instalacion; cargar
  URL="${1:-}"
  case "$URL" in https://*|http://*) ;; *) echo "Uso: ./instalar.sh avisos https://la-url-del-webhook"; exit 2 ;; esac
  [ -z "$UV" ] && { echo "Falta uv; corre primero ./instalar.sh"; exit 1; }
  cp "$AQUI/avisador.py" "$DEST/avisador.py"
  ( umask 077; printf '%s\n' "$URL" > "$DEST/webhook.url" )
  [ -f "$DEST/permitidos.txt" ] || printf '# Un número por línea, con indicativo (ej. 573001234567).\n# Vacío = el webhook recibe los mensajes de cualquier persona que te escriba.\n' > "$DEST/permitidos.txt"
  ENVXML="
    <key>WHATSAPP_BRIDGE_PORT</key><string>$PUERTO</string>
    <key>AVISADOR_DIR</key><string>$DEST</string>" \
    plist "$LABEL_AV" avisador.out "$UV" --directory "$DEST/mcp-server" run python "$DEST/avisador.py"
  sleep 8; tail -2 "$DEST/avisador.out" 2>/dev/null || true
  echo "Avisos encendidos. Para limitar de quién se avisa, edita $DEST/permitidos.txt"
}

quitar() {
  for L in "$LABEL" "$LABEL_MCP" "$LABEL_AV" "$LABEL_PUB"; do
    launchctl bootout "gui/$(id -u)/$L" 2>/dev/null || true; rm -f "$LA/$L.plist"
  done
  echo "Servicios apagados. La sesión y los mensajes siguen en $DEST."
  echo "Para borrar todo: rm -rf \"$DEST\" && security delete-generic-password -s $LLAVERO -a default"
  echo "y en el teléfono: WhatsApp > Dispositivos vinculados > cerrar la sesión de este computador."
}

case "${1:-instalar}" in
  instalar) instalar ;; servicio) servicio ;; mcp) mcp ;; estado) estado ;;
  publico|público) publico ;; privado) privado ;; llave-nueva) llave_nueva ;;
  avisos) avisos "${2:-}" ;; quitar) quitar ;;
  *) sed -n 2,11p "$0" ;;
esac
