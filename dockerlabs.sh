#!/bin/bash
# Copyright (c) 2026 Luis Alcaraz Baeza
# Licencia: PolyForm Noncommercial 1.0.0 (https://polyformproject.org/licenses/noncommercial/1.0.0/)
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# dockerlabs.sh - Lista y descarga máquinas de DockerLabs (https://dockerlabs.es) y sus writeups.
# Proyecto no oficial, sin relación con DockerLabs.
#
# Necesita: curl y python3 (vienen de serie en Kali).
# Los writeups solo se bajan si están en GitHub como archivo .md.

WEB="https://dockerlabs.es"
# Nombre con el que el script se presenta a la web, para que DockerLabs sepa de dónde vienen las peticiones
UA="Dockerlabs-CLI/1.0 (+https://github.com/luigi70289/Dockerlabs-CLI)"
VERDE="\e[32m"; ROJO="\e[31m"; AMARILLO="\e[33m"; AZUL="\e[34m"; FIN="\e[0m"

# Galletas (cookies) para iniciar sesión al enviar un writeup. Se borran al salir.
GALLETAS=$(mktemp)
trap 'rm -f "$GALLETAS"' EXIT

ayuda() {
    echo -e "\nUso: $0 [opciones]\n"
    echo -e "  -l               Lista todas las máquinas"
    echo -e "  -x <dificultad>  Lista las máquinas de una dificultad y te deja elegir una para descargar"
    echo -e "                   (muy-facil, facil, medio, dificil)"
    echo -e "  -xr <dificultad> Descarga una máquina al azar de esa dificultad y un writeup al azar de ella"
    echo -e "  -n <nombre>      Descarga la máquina con ese nombre"
    echo -e "  -w <nombre>      Descarga la máquina y te deja elegir uno de sus writeups de GitHub"
    echo -e "  -wr <nombre>     Descarga la máquina y un writeup al azar de ella"
    echo -e "  -e <num|autor>   Junto con -w: elige el writeup directamente (por número o por autor)"
    echo -e "  -s <maquina>     Envía (propone) un writeup de esa máquina a DockerLabs. Manda el ENLACE"
    echo -e "                   de tu writeup, no el archivo. Requiere tu cuenta de DockerLabs."
    echo -e "  -u <url>         Junto con -s: la URL de tu writeup (p. ej. tu .md en GitHub)"
    echo -e "  -t <texto|video> Junto con -s: tipo de writeup (por defecto: texto)"
    echo -e "  -L               Junto con -n, -w, -x...: tras descargar, levanta la máquina con docker load"
    echo -e "                   (se queda esperando; Ctrl+C la para y la borra)"
    echo -e "  -h               Muestra esta ayuda\n"
    echo -e "Ejemplos:"
    echo -e "  $0 -l"
    echo -e "  $0 -x facil"
    echo -e "  $0 -xr facil"
    echo -e "  $0 -n trust"
    echo -e "  $0 -w trust"
    echo -e "  $0 -wr trust"
    echo -e "  $0 -w trust -e AndresChili"
    echo -e "  $0 -n trust -L"
    echo
}

# Quita mayúsculas, tildes y espacios para comparar textos.
# Ej: "Muy Fácil" -> "muy-facil"
normalizar() {
    echo "$1" | sed 's/Á/a/g; s/É/e/g; s/Í/i/g; s/Ó/o/g; s/Ú/u/g; s/Ñ/n/g' \
        | tr '[:upper:]' '[:lower:]' \
        | sed 's/á/a/g; s/é/e/g; s/í/i/g; s/ó/o/g; s/ú/u/g; s/ñ/n/g; s/[ _]/-/g'
}

# Programa de Python que lee la portada de DockerLabs
read -r -d '' LEER_PORTADA <<'PY'
import sys, re, html, json, unicodedata
s = html.unescape(sys.stdin.read())
texto = r'"(?:[^"\\]|\\.)*"'
patron = r"presentacion\((" + texto + r"), (" + texto + r").*?/maquinas/(\d+)/descargar"
for nombre, dif, mid in re.findall(patron, s, re.S):
    nombre = json.loads(nombre)
    clave = unicodedata.normalize("NFKD", nombre).encode("ascii", "ignore").decode()
    clave = clave.lower().replace(" ", "-").replace("_", "-")
    print(f"maquinas/{mid}\t{json.loads(dif)}\t{nombre}\t{clave}")
PY

# Programa de Python que lee la lista de writeups y se queda solo con los
# que son un archivo .md en GitHub. Saca una línea por writeup:
# autor<TAB>enlace de GitHub<TAB>enlace para descargar el .md
read -r -d '' LEER_WRITEUPS <<'PY'
import sys, json, re
try:
    datos = json.load(sys.stdin)
except Exception:
    datos = []
vistos = set()
for w in datos:
    url = (w.get("url") or "").strip()
    m = re.match(r"^https://github\.com/([^/]+)/([^/]+)/blob/(.+\.md)$", url, re.I)
    if not m or url in vistos:
        continue
    vistos.add(url)
    raw = f"https://raw.githubusercontent.com/{m[1]}/{m[2]}/{m[3]}"
    autor = re.sub(r"[^A-Za-z0-9._-]", "_", w.get("name") or "anonimo")
    print(f"{autor}\t{url}\t{raw}")
PY

# Descarga la portada y guarda en CATALOGO una línea por máquina:
# maquinas/ID<TAB>dificultad<TAB>nombre<TAB>nombre-sin-tildes
cargar_catalogo() {
    local html
    if ! html=$(curl -A "$UA" -sfL -m 30 "$WEB"); then
        echo -e "${ROJO}[-] No se pudo conectar con DockerLabs.${FIN}" >&2
        exit 1
    fi
    CATALOGO=$(echo "$html" | python3 -c "$LEER_PORTADA")
    if [ -z "$CATALOGO" ]; then
        echo -e "${ROJO}[-] No se pudo leer la lista de máquinas (¿ha cambiado la web?).${FIN}" >&2
        exit 1
    fi
}

catalogo() { echo "$CATALOGO"; }

# Imprime la lista con colores. Recibe líneas id<TAB>dificultad<TAB>nombre
imprimir() {
    local i=0 id dif nombre color
    while IFS=$'\t' read -r id dif nombre _; do
        i=$((i + 1))
        case "$(normalizar "$dif")" in
            muy-facil) color=$AZUL ;;
            facil)     color=$VERDE ;;
            medio)     color=$AMARILLO ;;
            *)         color=$ROJO ;;
        esac
        # Relleno a mano: printf cuenta bytes y las tildes ocupan 2
        printf "  %3d) %s%*s ${color}%s${FIN}\n" "$i" "$nombre" $((30 - ${#nombre})) "" "$dif"
    done
}

# Busca una máquina por nombre (sin mirar mayúsculas). Devuelve su línea del catálogo.
buscar() {
    local busca exacta parecidas
    busca=$(normalizar "$1")
    exacta=$(catalogo | awk -F'\t' -v b="$busca" '$4 == b' | cut -f1-3)
    if [ -n "$exacta" ]; then echo "$exacta" | head -1; return 0; fi

    parecidas=$(catalogo | awk -F'\t' -v b="$busca" 'index($4, b)' | cut -f1-3)
    if [ "$(echo "$parecidas" | grep -c .)" -eq 1 ]; then
        echo "$parecidas"; return 0
    fi
    if [ -n "$parecidas" ]; then
        echo -e "${AMARILLO}[!] Hay varias máquinas que se parecen a '$1':${FIN}" >&2
        echo "$parecidas" | imprimir >&2
    else
        echo -e "${ROJO}[-] No existe ninguna máquina llamada '$1'. Usa -l para ver la lista.${FIN}" >&2
    fi
    return 1
}

# Descarga el .zip de una máquina. Recibe su línea del catálogo.
descargar() {
    local id dif nombre zip archivo
    IFS=$'\t' read -r id dif nombre <<< "$1"
    echo -e "\n${AZUL}[+]${FIN} Buscando la descarga de ${VERDE}$nombre${FIN} ($dif)..."
    zip=$(curl -A "$UA" -sfL -m 30 "$WEB/$id/descargar" \
        | grep -oE 'https://gestion-maquinas\.dockerlabs\.es/dl/[^"]+\.zip' | head -1)
    if [ -z "$zip" ]; then
        echo -e "${ROJO}[-] No encontré el enlace de descarga de $nombre.${FIN}"
        return 1
    fi
    archivo=$(basename "$zip")
    if curl -A "$UA" -fL --progress-bar -o "$archivo" "$zip"; then
        ULTIMO_ZIP="$archivo"
        echo -e "${VERDE}[+] Descargada: $archivo${FIN}"
        if [ -z "$LEVANTAR" ]; then
            echo -e "    Para empezar:"
            echo -e "      unzip $archivo"
            echo -e "      sudo bash auto_deploy.sh ${archivo%.zip}.tar\n"
        fi
    else
        rm -f "$archivo"
        echo -e "${ROJO}[-] Falló la descarga de $zip${FIN}"
        return 1
    fi
}

# Descomprime el .zip, carga la imagen con docker load y arranca el contenedor.
# Se queda esperando: con Ctrl+C se para y se borra el contenedor.
levantar() {
    local zip="$1" dir tar imagen nombre ip
    local -a D

    for herramienta in docker unzip; do
        command -v "$herramienta" >/dev/null || {
            echo -e "${ROJO}[-] Falta $herramienta. Instálalo con: sudo apt install $herramienta${FIN}"; return 1; }
    done
    # docker a secas si tu usuario puede usarlo; si no, con sudo
    if docker info >/dev/null 2>&1; then D=(docker); else D=(sudo docker); fi

    dir="${zip%.zip}"
    echo -e "\n${AZUL}[+]${FIN} Descomprimiendo $zip en ./$dir ..."
    unzip -oq "$zip" -d "$dir" || { echo -e "${ROJO}[-] No se pudo descomprimir $zip${FIN}"; return 1; }
    tar=$(find "$dir" -maxdepth 2 -name '*.tar' | head -1)
    if [ -z "$tar" ]; then
        echo -e "${ROJO}[-] No encontré ningún .tar dentro de $zip${FIN}"; return 1
    fi

    echo -e "${AZUL}[+]${FIN} Cargando la imagen con docker load (puede tardar un poco)..."
    imagen=$("${D[@]}" load -i "$tar" | sed -n 's/^Loaded image: //p' | tail -1)
    if [ -z "$imagen" ]; then
        echo -e "${ROJO}[-] docker load no devolvió ninguna imagen.${FIN}"; return 1
    fi

    nombre=$(basename "$tar" .tar | sed 's/[^A-Za-z0-9_.-]/_/g')
    if "${D[@]}" ps -a --format '{{.Names}}' | grep -qx "$nombre"; then
        echo -e "${ROJO}[-] Ya existe un contenedor llamado '$nombre'. Bórralo con: ${D[*]} rm -f $nombre${FIN}"
        return 1
    fi

    echo -e "${AZUL}[+]${FIN} Arrancando el contenedor $nombre..."
    "${D[@]}" run -d --rm --name "$nombre" "$imagen" >/dev/null || {
        echo -e "${ROJO}[-] No se pudo arrancar el contenedor.${FIN}"; return 1; }
    ip=$("${D[@]}" inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$nombre")

    trap '"${D[@]}" stop "$nombre" >/dev/null 2>&1; echo -e "\n${VERDE}[+] Máquina parada y borrada.${FIN}"; exit 0' INT TERM
    echo -e "\n${VERDE}[+] Máquina lista. IP: ${ip:-desconocida}${FIN}"
    echo -e "    Pulsa Ctrl+C para pararla y borrarla.\n"
    while "${D[@]}" ps -q --filter "name=^${nombre}$" | grep -q .; do
        sleep 1 &
        wait $!
    done
    echo -e "${AMARILLO}[!] El contenedor se ha parado.${FIN}"
}

# Si se pidió -L y hay una máquina descargada, la levanta.
levantar_si_toca() {
    [ -n "$LEVANTAR" ] || return 0
    if [ -z "$ULTIMO_ZIP" ]; then
        echo -e "${ROJO}[-] No hay ninguna máquina descargada que levantar.${FIN}"; return 1
    fi
    levantar "$ULTIMO_ZIP"
}

# Baja un writeup. Recibe su línea: autor<TAB>enlace<TAB>enlace del .md
bajar_writeup() {
    local autor url raw archivo
    IFS=$'\t' read -r autor url raw <<< "$1"
    archivo="${NOMBRE_MAQUINA// /_}_writeup_${autor}.md"
    if curl -A "$UA" -sfL -m 30 -o "$archivo" "$raw" && [ -s "$archivo" ]; then
        echo -e "${VERDE}[+] Writeup de $autor guardado: $archivo${FIN}\n"
        return 0
    fi
    rm -f "$archivo"
    echo -e "${AMARILLO}[!] No se pudo bajar el writeup de $autor ($url)${FIN}"
    return 1
}

# Prueba writeups al azar hasta que uno se descargue bien
bajar_al_azar() {
    local w
    while IFS= read -r w; do
        bajar_writeup "$w" && return 0
    done < <(echo "$1" | shuf)
    echo -e "${ROJO}[-] No se pudo bajar ningún writeup de $NOMBRE_MAQUINA.${FIN}"
    return 1
}

# Descarga un writeup (solo de GitHub) de una máquina.
writeup() {
    local linea id dif json lista total eleccion
    linea=$(buscar "$1") || return 1
    IFS=$'\t' read -r id dif NOMBRE_MAQUINA <<< "$linea"

    json=$(curl -A "$UA" -sfL -m 30 "$WEB/api/writeups/$(python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))' "$NOMBRE_MAQUINA")")
    lista=$(echo "$json" | python3 -c "$LEER_WRITEUPS")
    if [ -z "$lista" ]; then
        echo -e "${ROJO}[-] $NOMBRE_MAQUINA no tiene writeups en GitHub.${FIN}"
        return 1
    fi
    total=$(echo "$lista" | grep -c .)

    # -wr: uno al azar, sin enseñar la lista
    if [ -n "$AZAR" ]; then
        bajar_al_azar "$lista"
        return
    fi

    echo -e "\n${AZUL}[+]${FIN} Writeups de ${VERDE}$NOMBRE_MAQUINA${FIN} en GitHub ($total):"
    echo "$lista" | awk -F'\t' '{printf "  %3d) %-20s %s\n", NR, $1, $2}'

    eleccion=1
    if [ -n "$ELEGIDO" ]; then
        eleccion=$ELEGIDO
        # Si no es un número, buscamos el autor (sin mirar mayúsculas)
        if ! [[ "$eleccion" =~ ^[0-9]+$ ]]; then
            eleccion=$(echo "$lista" | awk -F'\t' -v a="$(echo "$ELEGIDO" | tr '[:upper:]' '[:lower:]')" \
                'tolower($1) == a {print NR; exit}')
            if [ -z "$eleccion" ]; then
                echo -e "${ROJO}[-] No hay ningún writeup de '$ELEGIDO' para $NOMBRE_MAQUINA.${FIN}"; return 1
            fi
        fi
    elif [ -t 0 ]; then
        read -rp $'\n¿Cuál quieres? (número, r = al azar, Enter = el 1): ' eleccion
        eleccion=${eleccion:-1}
        if [ "$eleccion" = "r" ]; then
            bajar_al_azar "$lista"
            return
        fi
    fi
    if ! [[ "$eleccion" =~ ^[0-9]+$ ]] || [ "$eleccion" -lt 1 ] || [ "$eleccion" -gt "$total" ]; then
        echo -e "${ROJO}[-] Número no válido.${FIN}"; return 1
    fi
    bajar_writeup "$(echo "$lista" | sed -n "${eleccion}p")"
}

# Envía (propone) un writeup a DockerLabs. No sube el archivo: manda el ENLACE de tu
# writeup (por ejemplo tu .md en GitHub) y queda pendiente de que el equipo lo revise.
#
# Necesita tu cuenta de DockerLabs. Para no dejar la contraseña en el historial, el
# script la pide en el momento (no se ve al teclear), o la lee de las variables
# DOCKERLABS_USER y DOCKERLABS_PASS si prefieres no escribirlas cada vez.
#
# Argumentos: nombre de la máquina, URL del writeup, tipo (texto|video).
enviar_writeup() {
    local maquina="$1" url="$2" tipo="${3:-texto}"

    if [ -z "$url" ]; then
        echo -e "${ROJO}[-] Falta la URL del writeup. Usa -u <url>. Ejemplo: $0 -s trust -u https://.../trust.md${FIN}"
        return 1
    fi
    case "$tipo" in
        texto|video) ;;
        *) echo -e "${ROJO}[-] El tipo debe ser 'texto' o 'video' (opción -t).${FIN}"; return 1 ;;
    esac

    # Comprobamos que la máquina existe y cogemos su nombre tal cual lo pide la web
    local linea id dif nombre
    linea=$(buscar "$maquina") || return 1
    IFS=$'\t' read -r id dif nombre <<< "$linea"

    # Credenciales: de las variables de entorno o preguntando en el momento
    local user="$DOCKERLABS_USER" pass="$DOCKERLABS_PASS"
    [ -z "$user" ] && { [ -t 0 ] && read -rp "Usuario de DockerLabs: " user; }
    [ -z "$pass" ] && { [ -t 0 ] && { read -rsp "Contraseña: " pass; echo; }; }
    if [ -z "$user" ] || [ -z "$pass" ]; then
        echo -e "${ROJO}[-] Necesito tu usuario y contraseña de DockerLabs para enviar el writeup.${FIN}"
        return 1
    fi

    # 1) Abrir el login para conseguir el csrf_token y la cookie de sesión
    local pagina csrf
    pagina=$(curl -A "$UA" -sfL -m 30 -c "$GALLETAS" "$WEB/login") || {
        echo -e "${ROJO}[-] No se pudo abrir el login de DockerLabs.${FIN}"; return 1; }
    csrf=$(echo "$pagina" | grep -oE 'name="csrf_token" value="[^"]+"' | head -1 \
        | sed -E 's/.*value="([^"]+)".*/\1/')

    # 2) Iniciar sesión
    local cuerpo resp
    cuerpo=$(python3 -c 'import json,sys; print(json.dumps({"username":sys.argv[1],"password":sys.argv[2]}))' "$user" "$pass")
    resp=$(curl -A "$UA" -s -m 30 -c "$GALLETAS" -b "$GALLETAS" \
        -H "Content-Type: application/json" -H "X-CSRFToken: $csrf" \
        -d "$cuerpo" "$WEB/api/auth/login")
    if ! echo "$resp" | python3 -c 'import json,sys
try: d=json.load(sys.stdin)
except Exception: d={}
sys.exit(0 if d.get("success") else 1)'; then
        local msg
        msg=$(echo "$resp" | python3 -c 'import json,sys
try: print(json.load(sys.stdin).get("message",""))
except Exception: print("")' 2>/dev/null)
        echo -e "${ROJO}[-] No se pudo iniciar sesión. ${msg:-Revisa tu usuario y contraseña.}${FIN}"
        return 1
    fi
    echo -e "${VERDE}[+] Sesión iniciada como $user.${FIN}"

    # 3) Token CSRF ya autenticado (lo cogemos de una página normal)
    local csrf2
    csrf2=$(curl -A "$UA" -sfL -m 30 -b "$GALLETAS" "$WEB/" \
        | grep -oE 'name="csrf-token" content="[^"]+"' | head -1 | sed -E 's/.*content="([^"]+)".*/\1/')
    [ -z "$csrf2" ] && csrf2="$csrf"

    # 4) Enviar el writeup
    echo -e "${AZUL}[+]${FIN} Enviando writeup de ${VERDE}$nombre${FIN} ($tipo): $url"
    cuerpo=$(python3 -c 'import json,sys; print(json.dumps({"maquina":sys.argv[1],"url":sys.argv[2],"tipo":sys.argv[3]}))' "$nombre" "$url" "$tipo")
    resp=$(curl -A "$UA" -s -m 30 -b "$GALLETAS" \
        -H "Content-Type: application/json" -H "X-CSRFToken: $csrf2" \
        -d "$cuerpo" "$WEB/api/submit_writeup")

    if echo "$resp" | python3 -c 'import json,sys
try: d=json.load(sys.stdin)
except Exception: d={}
sys.exit(0 if (d.get("success") or d.get("ok")) else 1)'; then
        echo -e "${VERDE}[+] Writeup enviado. Queda pendiente de que el equipo de DockerLabs lo revise.${FIN}"
    else
        local msg
        msg=$(echo "$resp" | python3 -c 'import json,sys
try: print(json.load(sys.stdin).get("error") or json.load(sys.stdin).get("message",""))
except Exception: print("")' 2>/dev/null)
        echo -e "${ROJO}[-] No se pudo enviar el writeup. ${msg:-Respuesta inesperada del servidor.}${FIN}"
        return 1
    fi
}

# ---------- Programa principal ----------

for herramienta in curl python3 shuf; do
    command -v "$herramienta" >/dev/null || { echo -e "${ROJO}[-] Falta $herramienta. Instálalo con: sudo apt install $herramienta${FIN}"; exit 1; }
done

[ $# -eq 0 ] && { ayuda; exit 0; }

# "-wr" = "-w" con writeup al azar; "-xr" = máquina al azar de una dificultad
args=()
for a in "$@"; do
    case "$a" in
        -wr|-rw) args+=("-r" "-w") ;;
        -xr|-rx) args+=("-r" "-x") ;;
        *)       args+=("$a") ;;
    esac
done
set -- "${args[@]}"

LISTAR=""; DIFICULTAD=""; NOMBRE=""; WRITEUP=""; ELEGIDO=""; AZAR=""; LEVANTAR=""; ULTIMO_ZIP=""
SUBIR=""; SUBIR_URL=""; SUBIR_TIPO="texto"
while getopts ":lx:n:w:e:s:u:t:rLh" opcion; do
    case $opcion in
        l) LISTAR=1 ;;
        x) DIFICULTAD=$(normalizar "$OPTARG") ;;
        n) NOMBRE=$OPTARG ;;
        w) WRITEUP=$OPTARG ;;
        e) ELEGIDO=$OPTARG ;;
        s) SUBIR=$OPTARG ;;
        u) SUBIR_URL=$OPTARG ;;
        t) SUBIR_TIPO=$OPTARG ;;
        r) AZAR=1 ;;
        L) LEVANTAR=1 ;;
        h) ayuda; exit 0 ;;
        :) echo -e "${ROJO}[-] A -$OPTARG le falta un valor.${FIN}"; ayuda; exit 1 ;;
        *) echo -e "${ROJO}[-] Opción no válida: -$OPTARG${FIN}"; ayuda; exit 1 ;;
    esac
done

if [ -n "$ELEGIDO" ] && [ -z "$WRITEUP" ]; then
    echo -e "${ROJO}[-] -e solo sirve junto con -w. Ejemplo: $0 -w trust -e 3${FIN}"; exit 1
fi
if [ -n "$AZAR" ] && [ -z "$WRITEUP" ] && [ -z "$DIFICULTAD" ]; then
    echo -e "${ROJO}[-] Usa -wr <máquina> o -xr <dificultad>. Ejemplo: $0 -xr facil${FIN}"; exit 1
fi

if [ -n "$LEVANTAR" ] && [ -z "$NOMBRE" ] && [ -z "$WRITEUP" ] && [ -z "$DIFICULTAD" ]; then
    echo -e "${ROJO}[-] -L necesita descargar una máquina. Ejemplo: $0 -n trust -L${FIN}"; exit 1
fi

# -w y -wr también bajan la máquina (si no se pidió ya otra con -n)
if [ -n "$WRITEUP" ] && [ -z "$NOMBRE" ]; then
    NOMBRE=$WRITEUP
fi

cargar_catalogo

if [ -n "$LISTAR" ]; then
    echo -e "\n${AZUL}[+]${FIN} Máquinas de DockerLabs:\n"
    catalogo | sort -t$'\t' -k3,3f | imprimir
    echo
fi

if [ -n "$DIFICULTAD" ]; then
    case "$DIFICULTAD" in
        muy-facil|facil|medio|dificil) ;;
        *) echo -e "${ROJO}[-] Dificultad no válida. Usa: muy-facil, facil, medio o dificil${FIN}"; exit 1 ;;
    esac
    filtradas=$(catalogo | while IFS=$'\t' read -r id dif nombre _; do
        [ "$(normalizar "$dif")" = "$DIFICULTAD" ] && printf '%s\t%s\t%s\n' "$id" "$dif" "$nombre"
    done | sort -t$'\t' -k3,3f)
    total=$(echo "$filtradas" | grep -c .)

    if [ -n "$AZAR" ] && [ -z "$WRITEUP" ]; then
        # -xr: una máquina al azar de esa dificultad, con un writeup al azar
        elegida=$(echo "$filtradas" | shuf -n 1)
        IFS=$'\t' read -r _ _ elegida_nombre <<< "$elegida"
        echo -e "\n${AZUL}[+]${FIN} Máquina elegida al azar: ${VERDE}$elegida_nombre${FIN}"
        descargar "$elegida"
        writeup "$elegida_nombre"
        levantar_si_toca
        exit
    fi

    echo -e "\n${AZUL}[+]${FIN} Máquinas de dificultad '$DIFICULTAD' ($total):\n"
    [ "$total" -gt 0 ] && echo "$filtradas" | imprimir

    if [ -t 0 ] && [ "$total" -gt 0 ]; then
        read -rp $'\nNúmero de la máquina a descargar (r = una al azar, Enter = ninguna): ' eleccion
        [ "$eleccion" = "r" ] && eleccion=$(( RANDOM % total + 1 ))
        if [[ "$eleccion" =~ ^[0-9]+$ ]] && [ "$eleccion" -ge 1 ] && [ "$eleccion" -le "$total" ]; then
            descargar "$(echo "$filtradas" | sed -n "${eleccion}p")"
        elif [ -n "$eleccion" ]; then
            echo -e "${ROJO}[-] Número no válido.${FIN}"
        fi
    fi
    echo
fi

if [ -n "$NOMBRE" ]; then
    linea=$(buscar "$NOMBRE") && descargar "$linea"
fi

if [ -n "$WRITEUP" ]; then
    writeup "$WRITEUP"
fi

if [ -n "$SUBIR" ]; then
    enviar_writeup "$SUBIR" "$SUBIR_URL" "$SUBIR_TIPO"
fi

levantar_si_toca
