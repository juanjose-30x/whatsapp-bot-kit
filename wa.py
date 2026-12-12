#!/usr/bin/env python3
"""wa: WhatsApp desde la terminal, para asistentes que corren comandos locales.

Habla con el puente de esta Mac (solo 127.0.0.1). Sirve para Grok Bot o cualquier
asistente que no pueda usar el conector MCP por URL.

  wa estado
  wa chats [N]                     últimos N chats (20 por defecto)
  wa leer <número o chat> [N]      últimos N mensajes de un chat (20 por defecto)
  wa buscar <texto>                busca contactos por nombre o número
  wa enviar <número> <texto...>    envía un texto (número con indicativo, ej. 573001234567)

Solo biblioteca estándar de Python.
"""
import json, os, sys, time, urllib.parse, urllib.request

DIR = os.path.dirname(os.path.realpath(__file__))


def puerto():
    try:
        for linea in open(os.path.join(DIR, ".env")):
            if linea.startswith("WHATSAPP_BRIDGE_PORT="):
                return linea.split("=", 1)[1].strip()
    except OSError:
        pass
    return os.environ.get("WHATSAPP_BRIDGE_PORT", "8090")


PUENTE = "http://127.0.0.1:%s" % puerto()


def pedir(metodo, ruta, cuerpo=None, **q):
    url = PUENTE + ruta + ("?" + urllib.parse.urlencode(q) if q else "")
    datos = json.dumps(cuerpo).encode() if cuerpo is not None else None
    req = urllib.request.Request(url, data=datos, method=metodo,
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit("El puente respondió %s: %s" % (e.code, e.read().decode()[:300]))
    except OSError:
        sys.exit("El puente no responde. Corre ./instalar.sh estado")


def jid(x):
    if "@" in x:
        return x
    n = "".join(c for c in x if c.isdigit())
    if not n:
        sys.exit("Número no válido: %s" % x)
    return n + "@s.whatsapp.net"


def hora(t):
    try:
        return time.strftime("%Y-%m-%d %H:%M", time.localtime(float(t)))
    except (TypeError, ValueError):
        return str(t or "")


def main(a):
    if not a or a[0] in ("-h", "--help", "ayuda"):
        print(__doc__.split("\n\n")[1]); return
    cmd, resto = a[0], a[1:]
    if cmd == "estado":
        d = pedir("GET", "/api/status")
        print("Conectado:", d.get("connected"), "· Número:", (d.get("device_jid") or "").split(":")[0].split("@")[0])
    elif cmd == "chats":
        n = int(resto[0]) if resto else 20
        for c in pedir("GET", "/api/chats", limit=n).get("chats", []):
            print(hora(c.get("last_message_time")), "|", c.get("name") or "", "|", c["jid"])
    elif cmd == "leer" and resto:
        n = int(resto[1]) if len(resto) > 1 else 20
        d = pedir("GET", "/api/messages", chat_jid=jid(resto[0]), limit=n)
        msgs = d.get("messages", d) if isinstance(d, dict) else d
        for m in sorted(msgs, key=lambda m: m.get("timestamp", 0)):
            quien = "yo" if m.get("is_from_me") else (m.get("sender_display") or m.get("sender_jid", ""))
            print(hora(m.get("timestamp")), "|", quien, "|", m.get("content_text") or "[%s]" % m.get("type", ""))
    elif cmd == "buscar" and resto:
        d = pedir("GET", "/api/contacts/search", q=" ".join(resto))
        for c in d.get("contacts", d) if isinstance(d, dict) else d:
            print(c.get("name") or c.get("push_name") or "", "|", c.get("jid", ""))
    elif cmd == "enviar" and len(resto) >= 2:
        texto = " ".join(resto[1:])
        d = pedir("POST", "/api/sends", {"send_type": "text", "recipient_jid": jid(resto[0]), "text": texto})
        borrador = d.get("draft_id") or d.get("id")
        if not borrador:
            sys.exit("No se pudo preparar el envío: %s" % d)
        r = pedir("POST", "/api/sends/%s/confirm" % borrador, {})
        print("Enviado." if r.get("success", True) else "No se envió: %s" % r)
    else:
        print(__doc__.split("\n\n")[1]); sys.exit(2)


if __name__ == "__main__":
    main(sys.argv[1:])
