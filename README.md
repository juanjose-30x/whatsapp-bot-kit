# Conecta tu WhatsApp a Grok

Este kit deja tu WhatsApp conectado a Grok desde tu Mac. Grok podrá leer tus chats, buscar contactos y enviar mensajes por ti. También funciona con cualquier otro asistente que acepte conectores MCP (Claude, Cursor y similares).

Funciona como WhatsApp Web: tu Mac queda como un «dispositivo vinculado» más de tu cuenta. Tus mensajes se guardan cifrados en tu Mac y no pasan por ningún servidor nuestro.

## Lo que necesitas
- Una Mac, Apple (M1 o más nueva) o Intel, encendida y con internet mientras quieras que Grok use tu WhatsApp.
- Tu teléfono con WhatsApp o WhatsApp Business.
- 10 minutos.

## 1. Instala (una sola vez)
1. Abre la app **Terminal**, pega esto y presiona Enter (descarga el kit y arranca el instalador):
   ```bash
   cd ~ && curl -L https://github.com/juanjose-30x/whatsapp-bot-kit/archive/refs/heads/main.tar.gz | tar xz && cd whatsapp-bot-kit-main && ./instalar.sh
   ```
   Si te pasaron el zip: descomprímelo, escribe `cd ` en Terminal, arrastra la carpeta a la ventana, presiona Enter y corre `./instalar.sh`.
   Si te dice que falta `uv`, copia el comando que te muestra, córrelo y repite `./instalar.sh`.
2. Aparece un código QR. En tu teléfono abre WhatsApp > **Dispositivos vinculados** > **Vincular un dispositivo** y escanéalo.
3. Cuando diga que quedó conectado, presiona Ctrl+C y corre:
   ```bash
   ./instalar.sh servicio
   ```
   Debe decir `Conectado: True` y mostrarte la URL de tu conector. Desde ahora arranca solo cada vez que prendas la Mac.

## 2. Conéctalo a Grok
Depende de dónde uses Grok.

**Grok en grok.com o en la app del teléfono.** Grok corre en internet y no puede ver tu Mac directamente, así que necesitas una URL pública:
1. Instala el túnel una vez (necesitas Homebrew): `brew install cloudflared`
2. Corre `./instalar.sh publico`. Te da una URL del tipo `https://algo.trycloudflare.com/<llave>/mcp`.
3. En Grok, agrega un conector o servidor MCP remoto y pega esa URL.

**Grok Bot o un asistente que corre en tu Mac.** Usa la URL local que mostró `./instalar.sh servicio` (vuelves a verla con `./instalar.sh mcp`). Si tu asistente no acepta conectores pero sí corre comandos, dale estos:
```bash
~/whatsapp-grok/wa.py chats              # últimos chats
~/whatsapp-grok/wa.py leer 573001234567  # mensajes de un chat
~/whatsapp-grok/wa.py buscar Ana         # buscar un contacto
~/whatsapp-grok/wa.py enviar 573001234567 Hola, ¿cómo vas?
```

**Prueba:** pídele a Grok «lista mis últimos 5 chats de WhatsApp».

## Seguridad: lee esto
- **La URL es la llave de tu WhatsApp.** Quien la tenga puede leer tus chats y escribir como tú. No la pegues en ningún otro lado ni la compartas.
- Si crees que alguien la vio, corre `./instalar.sh llave-nueva`. La URL anterior deja de funcionar al instante.
- Si no estás usando la URL pública, ciérrala con `./instalar.sh privado`. El conector sigue funcionando dentro de tu Mac.
- Antes de enviar, el conector prepara un borrador y lo confirma en un segundo paso. Revisa lo que Grok va a mandar antes de decirle que sí.

## Uso diario
| Para | Comando |
|---|---|
| Ver si está conectado y cuál es la URL pública | `./instalar.sh estado` |
| Ver la URL local | `./instalar.sh mcp` |
| Abrir o renovar la URL pública | `./instalar.sh publico` |
| Cerrar la URL pública | `./instalar.sh privado` |
| Cambiar la llave | `./instalar.sh llave-nueva` |
| Apagar todo | `./instalar.sh quitar` |

**La URL pública cambia** si la Mac se reinicia o se cae el internet. Corre `./instalar.sh estado` para ver la nueva y actualízala en Grok.

**Si dice `Conectado: False`:** la sesión venció o la cerraste desde el teléfono. Corre `./instalar.sh` y vuelve a escanear el QR. Tu teléfono debe conectarse a internet al menos una vez cada 14 días.

## Que Grok reaccione cuando te escriben (opcional)
El conector solo le da herramientas a Grok: Grok no se entera solo de que te llegó un mensaje. Si tu asistente te da un webhook (una URL que lo activa), corre:
```bash
./instalar.sh avisos https://la-url-del-webhook
```
Desde ese momento, cada mensaje que te llegue se envía a esa URL con el chat, el nombre y el texto. Los grupos no generan aviso. Para que solo avisen ciertas personas, escribe sus números en `~/whatsapp-grok/permitidos.txt`, uno por línea y con indicativo.

## Más de una línea en la misma Mac
Antepone `LINEA=nombre` a todos los comandos. Ejemplo para un segundo número:
```bash
LINEA=trabajo ./instalar.sh
LINEA=trabajo ./instalar.sh servicio
LINEA=trabajo ./instalar.sh publico
```
Cada línea queda en su propia carpeta (`~/whatsapp-grok-trabajo`), con su propio puerto y su propia llave.

## Cuida tu número
WhatsApp bloquea los números que se comportan como robots. Para evitarlo:
- No mandes más de 20 a 25 mensajes por día a personas que no te han escrito, y espácialos varios minutos.
- No pidas envíos masivos ni listas de difusión por aquí.
- Si notas avisos de WhatsApp sobre actividad inusual, para los envíos unos días.

## Borrar todo
1. `./instalar.sh quitar`. El comando te muestra cómo borrar la carpeta y la clave del Llavero.
2. En tu teléfono: WhatsApp > Dispositivos vinculados > cierra la sesión de este computador.

## Créditos
El puente de WhatsApp y el servidor MCP vienen de [adelaidasofia/whatsapp-mcp](https://github.com/adelaidasofia/whatsapp-mcp) (licencia MIT), con ajustes propios. El puente está compilado con la última versión de whatsmeow (diciembre de 2026). Solo funciona en macOS.
