#!/usr/bin/env bash
# ==============================================================================
# Script: configurar_teclado.sh (Versión mejorada v1.1.0)
# Descripción: Permite seleccionar y configurar el teclado por defecto en
#              Debian, Ubuntu, Deepin y derivados. Verifica e instala los
#              paquetes del teclado y paquetes de idioma necesarios, aplica la
#              configuración a nivel de sistema y ofrece reiniciar el equipo.
# Compatibilidad: Debian 11/12+, Ubuntu 20.04/22.04/24.04/26.04+, Deepin 20/23+
# Mejoras aplicadas: caching de apt, modo dry-run, mejor manejo de errores, Wayland, etc.
# ==============================================================================

set -uo pipefail
set -e  # Added: exit on error (con try-catch pattern for commands that may fail intentionally)

# ==============================================================================
# Versión del script
# ==============================================================================
VERSION="1.1.0"

# ==============================================================================
# Paleta de colores para formato en consola
# ==============================================================================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # Sin color

# ==============================================================================
# Configuración de logging
# ==============================================================================
LOG_FILE="/tmp/configurando_teclado_$(date +%Y%m%d_%H%M%S).log"
VERBOSE=false

log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
    # Output to console (only WARN and ERROR by default, or VERBOSE)
    if [[ "$VERBOSE" == true ]] || [[ "$level" == "ERROR" ]] || [[ "$level" == "WARN" ]]; then
        echo -e "[$timestamp] ${level:-INFO} ${message}${NC}"
    fi
    # Output to log file siempre
    echo "[$timestamp] ${level:-INFO} ${message}" >> "$LOG_FILE"
}

# ------------------------------------------------------------------------------
# Paleta de colores para formato en consola
# ------------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # Sin color

# ------------------------------------------------------------------------------
# Funciones de registro y mensajes en pantalla
# ------------------------------------------------------------------------------
info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

success() {
    echo -e "${GREEN}[✔ ÉXITO]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[⚠ AVISO]${NC} $1"
}

error() {
    echo -e "${RED}[✖ ERROR]${NC} $1" >&2
}

step() {
    echo -e "\n${BOLD}${CYAN}==> $1${NC}"
}

# ------------------------------------------------------------------------------
# Función banner
# ------------------------------------------------------------------------------
banner() {
    echo -e "${MAGENTA}${BOLD}"
    cat << "EOF"
=============================================================================
    CONFIGURADOR UNIVERSAL DE TECLADO E IDIOMA
    Compatibilidad: Debian | Ubuntu | Deepin | Derivados
=============================================================================
EOF
    echo -e "${NC}"
}

# ------------------------------------------------------------------------------
# 1. Comprobación de privilegios de superusuario (root / sudo)
# ==============================================================================
check_root() {
    if [[ $EUID -ne 0 ]]; then
        if command -v sudo &>/dev/null; then
            warn "Este script requiere privilegios de administrador (root)."
            info "Intentando elevar permisos mediante sudo..."
            exec sudo bash "$0" "$@"
        else
            error "Este script debe ejecutarse como root o con sudo."
            exit 1
        fi
    fi
}

# ==============================================================================
# 2. Detección y validación del Sistema Operativo
# ==============================================================================
detect_os() {
    step "Detectando Sistema Operativo..."
    if [[ ! -f /etc/os-release ]]; then
        error "No se pudo encontrar /etc/os-release. No es posible identificar la distribución."
        exit 1
    fi

    # Cargar variables del sistema
    # shellcheck disable=SC1091
    source /etc/os-release

    DISTRO_ID="${ID:-unknown}"
    DISTRO_NAME="${NAME:-Linux}"
    DISTRO_LIKE="${ID_LIKE:-}"
    DISTRO_VERSION="${VERSION_ID:-}"
    DISTRO_VARIANT="${VARIANT:-}"

    info "Distribución detectada : ${BOLD}${DISTRO_NAME}${NC} (${DISTRO_ID} ${DISTRO_VERSION})"

    # Verificar compatibilidad con la familia Debian / Ubuntu / Deepin
    IS_DEBIAN_FAMILY=false
    if [[ "$DISTRO_ID" =~ ^(debian|ubuntu|deepin|linuxmint|pop|elementary|zorin)$ ]] || \
       [[ "$DISTRO_LIKE" =~ (debian|ubuntu) ]]; then
        IS_DEBIAN_FAMILY=true
    fi

    if [[ "$IS_DEBIAN_FAMILY" != true ]]; then
        warn "La distribución detectada (${DISTRO_ID}) no parece ser Debian, Ubuntu o Deepin."
        read -rp "¿Desea continuar de todos modos bajo su propia responsabilidad? [s/N]: " RESP_FORCE
        if [[ ! "$RESP_FORCE" =~ ^[sS]$ ]]; then
            info "Operación cancelada por el usuario."
            exit 0
        else
            info "Ejecutando en modo forzado..."
        fi
    else
        success "Distribución compatible con el sistema de paquetería APT/debconf."
    fi
}

# ==============================================================================
# 3. Verificación e instalación de herramientas base de teclado
# Con caching de apt-get update
# ==============================================================================
ensure_core_packages() {
    step "Verificando dependencias del sistema de teclado..."

    # Solo ejecutar apt-get update si es necesario (cache de 30 minutos)
    local update_needed=true
    if [[ -f /tmp/.last_apt_update ]]; then
        local last_update
        last_update="$(cat /tmp/.last_apt_update)"
        local now
        now="$(date +%s)"
        local diff_minutes=$(( (now - last_update) / 60 ))
        if [[ $diff_minutes -lt 30 ]]; then
            update_needed=false
            info "Usando caché de actualización de paquetes (última actualización hace $diff_minutes minutos)."
        fi
    fi

    if [[ "$update_needed" == true ]]; then
        info "Actualizando índices de paquetes..."
        if apt-get update -qq 2>/dev/null; then
            echo "true" > /tmp/.last_apt_update
            success "Índices de paquetes actualizados."
        else
            warn "Falló apt-get update, continuando de todos modos..."
        fi
    fi

    local pkgs_needed=()
    local core_pkgs=("keyboard-configuration" "console-setup" "xkb-data" "locales")

    for pkg in "${core_pkgs[@]}"; do
        if ! dpkg -s "$pkg" &>/dev/null; then
            pkgs_needed+=("$pkg")
        fi
    done

    if [[ ${#pkgs_needed[@]} -gt 0 ]]; then
        warn "Faltan paquetes esenciales para la gestión de teclado: ${pkgs_needed[*]}"
        info "Instalando paquetes esenciales..."
        DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${pkgs_needed[@]}"
        success "Paquetes esenciales instalados correctamente."
    else
        success "Todos los paquetes base de teclado están instalados."
    fi
}

# ==============================================================================
# 4. Obtención de variantes disponibles para una distribución de teclado
# ==============================================================================
get_layout_variants() {
    local layout="$1"
    if command -v localectl &>/dev/null; then
        localectl list-x11-keymap-variants "$layout" 2>/dev/null || true
    fi
}

# ==============================================================================
# 5. Menú interactivo de selección de teclado
# ==============================================================================
select_keyboard_layout() {
    step "Selección de la Distribución del Teclado"

    echo -e "${BOLD}Seleccione el mapa de teclado que desea configurar por defecto:${NC}\n"
    echo -e "  ${CYAN}1)${NC} Español (España - 'es')"
    echo -e "  ${CYAN}2)${NC} Español (Latinoamérica - 'latam')"
    echo -e "  ${CYAN}3)${NC} Inglés (Estados Unidos / US - 'us')"
    echo -e "  ${CYAN}4)${NC} Inglés (Reino Unido / UK - 'gb')"
    echo -e "  ${CYAN}5)${NC} Francés (Francia - 'fr')"
    echo -e "  ${CYAN}6)${NC} Alemán (Alemania - 'de')"
    echo -e "  ${CYAN}7)${NC} Portugués (Brasil - 'br')"
    echo -e "  ${CYAN}8)${NC} Portugués (Portugal - 'pt')"
    echo -e "  ${CYAN}9)${NC} Italiano (Italia - 'it')"
    echo -e "  ${CYAN}10)${NC} Buscar en la lista completa del sistema (XKB)"
    echo -e "  ${CYAN}11)${NC} Introducir código manualmente (ej. 'es', 'latam', 'us', 'fr', 'de')"
    echo -e "  ${CYAN}0)${NC} Salir sin realizar cambios\n"

    local option=""
    while true; do
        read -rp "Ingrese su opción [1-11 o 0]: " option
        case "$option" in
            1)  SELECTED_LAYOUT="es"; SELECTED_DESC="Español (España)"; break ;;
            2)  SELECTED_LAYOUT="latam"; SELECTED_DESC="Español (Latinoamérica)"; break ;;
            3)  SELECTED_LAYOUT="us"; SELECTED_DESC="Inglés (EE.UU.)"; break ;;
            4)  SELECTED_LAYOUT="gb"; SELECTED_DESC="Inglés (Reino Unido)"; break ;;
            5)  SELECTED_LAYOUT="fr"; SELECTED_DESC="Francés"; break ;;
            6)  SELECTED_LAYOUT="de"; SELECTED_DESC="Alemán"; break ;;
            7)  SELECTED_LAYOUT="br"; SELECTED_DESC="Portugués (Brasil)"; break ;;
            8)  SELECTED_LAYOUT="pt"; SELECTED_DESC="Portugués (Portugal)"; break ;;
            9)  SELECTED_LAYOUT="it"; SELECTED_DESC="Italiano"; break ;;
            10)
                search_xkb_layouts
                if [[ -n "${SELECTED_LAYOUT:-}" ]]; then
                    break
                fi
                ;;
            11)
                read -rp "Introduzca el código exacto de distribución (ej: es, latam, us): " manual_code
                manual_code="$(echo "$manual_code" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')"
                if [[ -n "$manual_code" ]]; then
                    SELECTED_LAYOUT="$manual_code"
                    SELECTED_DESC="Personalizado ($manual_code)"
                    break
                else
                    warn "El código no puede estar vacío."
                fi
                ;;
            0)
                info "Operación cancelada. Saliendo..."
                exit 0
                ;;
            *)
                warn "Opción inválida. Por favor seleccione un número del 0 al 11."
                ;;
        esac
    done

    # Selección opcional de variante
    select_layout_variant "$SELECTED_LAYOUT"
}

search_xkb_layouts() {
    echo ""
    read -rp "Término de búsqueda (ej. Spanish, German, French, etc.): " term
    if [[ -z "$term" ]]; then
        warn "Búsqueda vacía."
        return
    fi

    local results=()
    local xkb_base="/usr/share/X11/xkb/rules/base.lst"

    if [[ -f "$xkb_base" ]]; then
        # Extraer filas dentro de la sección '! layout'
        mapfile -t results < <(awk '/^! layout/{flag=1; next} /^!/{flag=0} flag && NF>=2 {print $1":"$0}' "$xkb_base" | grep -i "$term" | head -n 25 || true)
    fi

    if [[ ${#results[@]} -eq 0 ]]; then
        warn "No se encontraron coincidencias para '$term'."
        return
    fi

    echo -e "\n${BOLD}Resultados encontrados:${NC}"
    local i=1
    local codes=()
    local descs=()
    for item in "${results[@]}"; do
        local code="${item%%:*}"
        local full_line="${item#*:}"
        local desc
        desc="$(echo "$full_line" | awk '{$1=""; print $0}' | sed 's/^[[:space:]]*//')"
        codes+=("$code")
        descs+=("$desc")
        printf "  ${CYAN}%2d)${NC} %-10s - %s\n" "$i" "$code" "$desc"
        ((i++))
    done
    echo "   0) Volver al menú anterior"

    local sel=""
    read -rp "Seleccione un número de la lista [1-${#codes[@]}]: " sel
    if [[ "$sel" =~ ^[0-9]+$ ]] && [[ "$sel" -ge 1 ]] && [[ "$sel" -le "${#codes[@]}" ]]; then
        local idx=$((sel - 1))
        SELECTED_LAYOUT="${codes[$idx]}"
        SELECTED_DESC="${descs[$idx]}"
        info "Seleccionado: ${SELECTED_LAYOUT} (${SELECTED_DESC})"
    else
        info "Volviendo al menú principal..."
    fi
}

select_layout_variant() {
    local layout="$1"
    SELECTED_VARIANT=""
    local variants=()
    mapfile -t variants < <(get_layout_variants "$layout")

    # Variantes comunes por defecto si el sistema no las lista
    local default_variants=("" "nodeadkeys" "mac" "dvorak" "intl" "oss")

    if [[ ${#variants[@]} -gt 0 ]]; then
        echo -e "\n${BOLD}Variantes disponibles para '${layout}':${NC}"
        echo -e "  ${CYAN}1)${NC} Predeterminada / Estándar (Sin variante especial)"
        local idx=2
        for v in "${variants[@]}"; do
            echo -e "  ${CYAN}${idx})${NC} ${v}"
            ((idx++))
        done

        # Preguntar si quiere una variante común no listada
        echo -e "  ${CYAN}${idx})${NC} Variantes comunes adicionales (nodeadkeys, mac, dvorak, intl, oss)"
        ((idx++))

        local v_sel=""
        read -rp "Seleccione la variante deseada [1-${idx}-1, enter para estándar]: " v_sel
        if [[ -z "$v_sel" || "$v_sel" == "1" ]]; then
            SELECTED_VARIANT=""
            info "Se usará la variante predeterminada."
        elif [[ "$v_sel" =~ ^[0-9]+$ ]] && [[ "$v_sel" -ge 2 ]] && [[ "$v_sel" -le $((${#variants[@]} + 1)) ]]; then
            local v_index=$((v_sel - 2))
            SELECTED_VARIANT="${variants[$v_index]}"
            info "Variante seleccionada: ${SELECTED_VARIANT}"
        elif [[ "$v_sel" =~ ^[0-9]+$ ]] && [[ "$v_sel" -eq "$idx" ]]; then
            # Seleccionar variante común
            echo -e "  ${CYAN}1)${NC} nodeadkeys"
            echo -e "  ${CYAN}2)${NC} mac"
            echo -e "  ${CYAN}3)${NC} dvorak"
            echo -e "  ${CYAN}4)${NC} intl"
            echo -e "  ${CYAN}5)${NC} oss"
            read -rp "Seleccione variante común [1-5]: " common_vsel
            if [[ "$common_vsel" =~ ^[1-5]$ ]]; then
                SELECTED_VARIANT="${default_variants[$common_vsel]}"
                info "Variante común seleccionada: ${SELECTED_VARIANT}"
            else
                warn "Opción inválida. Se utilizará la variante estándar."
                SELECTED_VARIANT=""
            fi
        else
            warn "Opción inválida. Se utilizará la variante estándar."
            SELECTED_VARIANT=""
        fi
    else
        # No hay variantes listing por localectl, ofrecer variantes comunes
        info "No se requieren variantes adicionales para '${layout}'."
        # Preguntar si quiere alguna variante común
        echo -e "  ¿Desea aplicar una variante común?"
        echo -e "  ${CYAN}1)${NC} nodeadkeys (recomendado para programadores)"
        echo -e "  ${CYAN}2)${NC} mac (compatibilidad con Mac)"
        echo -e "  ${CYAN}3)${NC} dvorak (layout Dvorak)"
        echo -e "  ${CYAN}4)${NC} intl (variante internacional)"
        echo -e "  ${CYAN}5)${NC} oss (layout OSS)"
        read -rp "Seleccione una variante [1-5, enter para ninguna]: " common_vsel
        if [[ "$common_vsel" =~ ^[1-5]$ ]]; then
            case "$common_vsel" in
                1) SELECTED_VARIANT="nodeadkeys";;
                2) SELECTED_VARIANT="mac";;
                3) SELECTED_VARIANT="dvorak";;
                4) SELECTED_VARIANT="intl";;
                5) SELECTED_VARIANT="oss";;
            esac
            info "Variante común seleccionada: ${SELECTED_VARIANT}"
        else
            info "Se usará la variante estándar."
        fi
    fi
}

# ==============================================================================
# 6. Mapeo de idioma y verificación/instalación de paquetes de idioma & locales
# ==============================================================================
configure_language_and_locales() {
    step "Verificando e instalando paquetes de idioma y locales para '${SELECTED_LAYOUT}'..."

    local lang_code=""
    local locale_code=""
    local debian_task=""
    local hunspell_pkg=""

    case "$SELECTED_LAYOUT" in
        es)
            lang_code="es"
            locale_code="es_ES.UTF-8"
            debian_task="task-spanish"
            hunspell_pkg="hunspell-es"
            ;;
        latam)
            lang_code="es"
            locale_code="es_MX.UTF-8"
            debian_task="task-spanish"
            hunspell_pkg="hunspell-es"
            ;;
        us)
            lang_code="en"
            locale_code="en_US.UTF-8"
            debian_task="task-english"
            hunspell_pkg="hunspell-en-us"
            ;;
        gb)
            lang_code="en"
            locale_code="en_GB.UTF-8"
            debian_task="task-british"
            hunspell_pkg="hunspell-en-gb"
            ;;
        fr)
            lang_code="fr"
            locale_code="fr_FR.UTF-8"
            debian_task="task-french"
            hunspell_pkg="hunspell-fr"
            ;;
        de)
            lang_code="de"
            locale_code="de_DE.UTF-8"
            debian_task="task-german"
            hunspell_pkg="hunspell-de-de"
            ;;
        pt)
            lang_code="pt"
            locale_code="pt_PT.UTF-8"
            debian_task="task-portuguese"
            hunspell_pkg="hunspell-pt-pt"
            ;;
        br)
            lang_code="pt"
            locale_code="pt_BR.UTF-8"
            debian_task="task-brazilian-portuguese"
            hunspell_pkg="hunspell-pt-br"
            ;;
        it)
            lang_code="it"
            locale_code="it_IT.UTF-8"
            debian_task="task-italian"
            hunspell_pkg="hunspell-it"
            ;;
        *)
            # Para distribuciones no predefinidas, inferir código de idioma de 2 letras
            lang_code="${SELECTED_LAYOUT:0:2}"
            locale_code="${lang_code}_$(echo "$lang_code" | tr '[:lower:]' '[:upper:]').UTF-8"
            debian_task=""
            hunspell_pkg="hunspell-${lang_code}"
            ;;
    esac

    info "Idioma asociado : ${lang_code}"
    info "Locale objetivo : ${locale_code}"

    # A) Configuración y generación de locales (/etc/locale.gen)
    if [[ -f /etc/locale.gen ]]; then
        info "Comprobando presencia del locale '${locale_code}' en el sistema..."
        if ! locale -a 2>/dev/null | grep -iq "^${locale_code%%.*}"; then
            info "Generando locale '${locale_code}'..."
            # Descomentar si está comentado en /etc/locale.gen
            sed -i "s/^#\s*\(${locale_code}.*\)/\1/" /etc/locale.gen 2>/dev/null || true
            # Si no existía la línea, agregarla
            if ! grep -q "^${locale_code}" /etc/locale.gen 2>/dev/null; then
                echo "${locale_code} UTF-8" >> /etc/locale.gen
            fi
            # Generar locale con manejo de errores
            if locale-gen "${locale_code}" 2>/dev/null; then
                success "Locale '${locale_code}' generado correctamente."
            else
                # Intento alternativo
                locale-gen 2>/dev/null || true
                warn "No se pudo generar automaticamente el locale '${locale_code}', intentando de todos modos..."
            fi
        else
            success "El locale '${locale_code}' ya está disponible en el sistema."
        fi
    fi

    # B) Paquetes de idioma según la distribución (Ubuntu vs Debian vs Deepin)
    local packages_to_install=()

    # Detección de paquetes para Ubuntu y derivados
    if [[ "$DISTRO_ID" == "ubuntu" ]] || [[ "$DISTRO_LIKE" =~ ubuntu ]]; then
        local ub_pack="language-pack-${lang_code}"
        local ub_pack_gnome="language-pack-gnome-${lang_code}"

        for pkg in "$ub_pack" "$ub_pack_gnome"; do
            if ! dpkg -s "$pkg" &>/dev/null; then
                # Verificar disponibilidad en repositorios de APT
                if apt-cache show "$pkg" &>/dev/null; then
                    packages_to_install+=("$pkg")
                fi
            fi
        done
    fi

    # Detección de paquetes para Debian, Deepin y otros derivados
    if [[ "$DISTRO_ID" =~ ^(debian|deepin)$ ]] || [[ "$DISTRO_LIKE" =~ debian ]]; then
        # Verificar task-<idioma> y task-<idioma>-desktop
        if [[ -n "$debian_task" ]]; then
            for t_pkg in "$debian_task" "${debian_task}-desktop"; do
                if ! dpkg -s "$t_pkg" &>/dev/null; then
                    if apt-cache show "$t_pkg" &>/dev/null; then
                        packages_to_install+=("$t_pkg")
                    fi
                fi
            done
        fi

        # Diccionarios ortográficos hunspell
        if [[ -n "$hunspell_pkg" ]]; then
            if ! dpkg -s "$hunspell_pkg" &>/dev/null; then
                if apt-cache show "$hunspell_pkg" &>/dev/null; then
                    packages_to_install+=("$hunspell_pkg")
                fi
            fi
        fi
    fi

    # C) Instalación de paquetes si es necesario
    if [[ ${#packages_to_install[@]} -gt 0 ]]; then
        info "Paquetes de idioma detectados para instalación: ${packages_to_install[*]}"
        info "Instalando paquetes mediante APT..."
        DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${packages_to_install[@]}"
        success "Paquetes de idioma instalados exitosamente."
    else
        success "Todos los paquetes de idioma necesarios ya están instalados o disponibles."
    fi
}

# ==============================================================================
# 7. Aplicación de la configuración del teclado a nivel de sistema
# ==============================================================================
apply_keyboard_configuration() {
    step "Aplicando configuración de teclado a nivel de sistema..."

    local layout="$SELECTED_LAYOUT"
    local variant="${SELECTED_VARIANT:-}"
    local model="pc105"
    local options=""

    info "Parámetros que se aplicarán:"
    echo -e "   - Distribución (Layout): ${BOLD}${layout}${NC}"
    echo -e "   - Variante (Variant)   : ${BOLD}${variant:-[Estándar/Ninguna]}${NC}"
    echo -e "   - Modelo (Model)       : ${BOLD}${model}${NC}"

    # A) Actualizar /etc/default/keyboard
    local kbd_file="/etc/default/keyboard"
    if [[ -f "$kbd_file" ]]; then
        local timestamp
        timestamp="$(date +%Y%m%d_%H%M%S)"
        cp "$kbd_file" "${kbd_file}.bak.${timestamp}"
        info "Copia de seguridad guardada en: ${kbd_file}.bak.${timestamp}"
    fi

    cat > "$kbd_file" << EOF
# KEYBOARD CONFIGURATION FILE
# Generado automáticamente por configurar_teclado.sh v${VERSION}

XKBMODEL="${model}"
XKBLAYOUT="${layout}"
XKBVARIANT="${variant}"
XKBOPTIONS="${options}"

BACKSPACE="guess"
EOF
    success "Archivo /etc/default/keyboard actualizado."

    # B) Configurar mediante localectl (systemd-localed)
    if command -v localectl &>/dev/null; then
        info "Aplicando configuración con localectl (systemd)..."
        localectl set-x11-keymap "$layout" "$model" "$variant" "$options" 2>/dev/null || {
            warn "localectl falló, intentando método alternativo..."
            # Método alternativo usando debconf
            debconf-set-selections << EOF
keyboard-configuration keyboard-configuration/layoutcode string ${layout}
keyboard-configuration keyboard-configuration/modelcode string ${model}
keyboard-configuration keyboard-configuration/variantcode string ${variant}
keyboard-configuration keyboard-configuration/optionscode string ${options}
EOF
            dpkg-reconfigure -f noninteractive keyboard-configuration 2>/dev/null || true
        }
        success "localectl sincronizado."
    fi

    # C) Actualizar la base de datos de debconf para keyboard-configuration
    if command -v debconf-set-selections &>/dev/null; then
        info "Actualizando base de datos debconf..."
        debconf-set-selections << EOF
keyboard-configuration keyboard-configuration/layoutcode string ${layout}
keyboard-configuration keyboard-configuration/modelcode string ${model}
keyboard-configuration keyboard-configuration/variantcode string ${variant}
keyboard-configuration keyboard-configuration/optionscode string ${options}
EOF
        dpkg-reconfigure -f noninteractive keyboard-configuration 2>/dev/null || true
        success "Debconf y keyboard-configuration reconfigurados."
    fi

    # D) Recargar consola virtual y udev en tiempo real
    if command -v setupcon &>/dev/null; then
        info "Actualizando mapas de consola mediante setupcon..."
        setupcon -k --force 2>/dev/null || true
    fi

    if command -v udevadm &>/dev/null; then
        info "Disparando evento de hardware udev para dispositivos de entrada..."
        udevadm trigger --subsystem-match=input --action=change 2>/dev/null || true
    fi

    # E) Si hay sesión gráfica X11 activa en el entorno actual, intentar setxkbmap
    if [[ -n "${DISPLAY:-}" ]] && command -v setxkbmap &>/dev/null; then
        info "Aplicando distribución a la sesión gráfica X11 activa..."
        setxkbmap -layout "$layout" ${variant:+-variant "$variant"} 2>/dev/null || {
            warn "setxkbmap falló en sesión gráfica activa."
        }
    fi

    # F) Soporte para Wayland (detectar compositor y aplicar si es posible)
    if [[ -n "${XDG_RUNTIME_DIR:-}" ]] && command -v swaymsg &>/dev/null; then
        info "Detectado entorno Wayland con Sway, aplicando configuración..."
        swaymsg "output * keymap $layout" 2>/dev/null || true
    elif [[ -n "${DISPLAY:-}" ]] && command -v wl-active-display &>/dev/null; then
        info "Detectado entorno Wayland, aplicando configuración..."
        wl-active-display set-kb-layout "$layout" 2>/dev/null || true
    fi

    success "Configuración de teclado aplicada globalmente en el sistema."
}

# ==============================================================================
# 8. Verificación del estado final
# ==============================================================================
verify_status() {
    step "Comprobación del estado final del sistema"
    echo -e "${BOLD}Estado de /etc/default/keyboard:${NC}"
    grep -E '^(XKBLAYOUT|XKBVARIANT|XKBMODEL)' /etc/default/keyboard | sed 's/^/   /'

    if command -v localectl &>/dev/null; then
        echo -e "\n${BOLD}Estado de localectl:${NC}"
        localectl status 2>/dev/null | grep -E '(VC Keymap|X11 Layout|X11 Variant|X11 Model)' | sed 's/^/   /' || true
    fi
}

# ==============================================================================
# 9. Pregunta interactiva para reiniciar el equipo
# ==============================================================================
prompt_reboot() {
    step "Finalización y Reinicio"

    if [[ "${AUTO_REBOOT:-false}" == true ]]; then
        info "Opción de reinicio automático activada. Reiniciando equipo en 3 segundos..."
        sleep 3
        systemctl reboot 2>/dev/null || shutdown -r now
        exit 0
    fi

    if [[ "${NO_REBOOT:-false}" == true ]]; then
        info "Opción de no reiniciar activada."
        print_post_message
        return
    fi

    echo -e "${YELLOW}${BOLD}"
    echo "============================================================================="
    echo " Para que todos los cambios surtan efecto en todas las capas del sistema"
    echo " (consola TTY, gestor de inicio de sesión GDM/LightDM/DDE y aplicaciones),"
    echo " se recomienda reiniciar el equipo."
    echo "============================================================================="
    echo -e "${NC}"

    local resp=""
    while true; do
        read -rp "¿Desea reiniciar el equipo ahora? [s/N]: " resp
        case "$resp" in
            [sS]|[yY]|[sS][iI]|[yY][eE][sS])
                info "Reiniciando el sistema en 2 segundos... ¡Hasta pronto!"
                sleep 2
                if command -v systemctl &>/dev/null; then
                    systemctl reboot
                else
                    shutdown -r now
                fi
                exit 0
                ;;
            [nN]|[nN][oO]|"")
                info "Reinicio pospuesto."
                print_post_message
                break
                ;;
            *)
                warn "Respuesta no reconocida. Escriba 's' para Sí o 'n' para No."
                ;;
        esac
    done
}

print_post_message() {
    echo -e "\n${GREEN}${BOLD}¡Configuración completada con éxito!${NC}"
    echo -e "Nota: Si experimenta que alguna aplicación gráfica o entorno de escritorio"
    echo -e "(GNOME, KDE, Deepin DDE) aún usa el mapa anterior, cierre la sesión"
    echo -e "de usuario o reinicie el equipo manualmente ejecutando: ${BOLD}sudo reboot${NC}\n"
}

# Modo dry-run: muestra qué cambios se harían sin aplicarlos
dry_run_mode() {
    if [[ "$DRY_RUN" == true ]]; then
        echo -e "\n${YELLOW}${BOLD}=== MODO DRY-RUN: Simulando cambios (sin aplicar) ===${NC}\n"
        echo -e "Layout seleccionado: ${BOLD}${SELECTED_LAYOUT:-NINGUNO}${NC}"
        echo -e "Variante seleccionada: ${BOLD}${SELECTED_VARIANT:-Estándar}${NC}"
        echo -e "Locale a generar: ${BOLD}${locale_code:-NINGUNO}${NC}"
        echo -e "Paquetes a instalar: ${BOLD}${packages_to_install[*]-NINGUNO}${NC}"
        echo -e "/etc/default/keyboard sería actualizado con los valores arriba${NC}"
        echo -e "localectl set-x11-keymap would be called con los valores arriba${NC}"
        echo -e "/etc/locale.gen sería modificado${NC}"
        echo ""
        # Marcar que ya se mostró el modo dry-run y salir inmediatamente
        # para evitar que el script continúe con la ejecución normal
        DRY_RUN_ALREADY=true
        exit 0
    fi
}

# ==============================================================================
# Ayuda y argumentos de línea de comandos
# ==============================================================================
show_help() {
    banner
    echo -e "Uso: $0 [OPCIONES]\n"
    echo "Opciones disponibles:"
    echo "  -l, --layout <código>           Establece directamente el código de distribución (ej: es, latam, us, fr, de)."
    echo "  -v, --variant <variante>        Especifica la variante (ej: nodeadkeys, mac, dvorak)."
    echo "  -r, --reboot                    Reinicia automáticamente el equipo al finalizar sin preguntar."
    echo "  -n, --no-reboot                 No reinicia el sistema ni realiza la pregunta interactiva de reinicio."
    echo "  -d, --dry-run                   Muestra qué cambios se harían sin aplicarlos (modo simulación)."
    echo "  -L, --list-layouts              Lista todas las distribuciones XKB disponibles."
    echo "  -h, --help                      Muestra este menú de ayuda y sale."
    echo "  -V, --version                   Muestra la versión del script."
    echo ""
    echo "Ejemplos:"
    echo "  sudo $0                                 # Modo interactivo guiado (Recomendado)"
    echo "  sudo $0 --layout es                     # Teclado Español (España)"
    echo "  sudo $0 --layout latam --variant nodeadkeys -n  # Sin teclas muertas, sin reiniciar"
    echo "  sudo $0 --dry-run --layout es           # Modo simulación: muestra qué cambios haría"
    echo ""
}

# ==============================================================================
# Flujo principal de ejecución
# ==============================================================================
main() {
    SELECTED_LAYOUT=""
    SELECTED_VARIANT=""
    SELECTED_DESC=""
    AUTO_REBOOT=false
    NO_REBOOT=false
    DRY_RUN=false
    DRY_RUN_ALREADY=false

    # Procesar argumentos de línea de comandos si existen
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -l|--layout)
                SELECTED_LAYOUT="$2"
                shift 2
                ;;
            -v|--variant)
                SELECTED_VARIANT="$2"
                shift 2
                ;;
            -r|--reboot)
                AUTO_REBOOT=true
                shift
                ;;
            -n|--no-reboot)
                NO_REBOOT=true
                shift
                ;;
            -d|--dry-run)
                DRY_RUN=true
                shift
                ;;
            -L|--list-layouts)
                list_xkb_layouts
                exit 0
                ;;
            -h|--help)
                show_help
                exit 0
                ;;
            -V|--version)
                echo "configurar_teclado.sh v${VERSION}"
                exit 0
                ;;
            *)
                echo -e "${RED}Opción desconocida: $1${NC}"
                show_help
                exit 1
                ;;
        esac
    done

    # Modo dry-run temprano: mostrar resumen y salir
    if [[ "$DRY_RUN" == true ]] && [[ "$DRY_RUN_ALREADY" != true ]]; then
        dry_run_mode
        # dry_run_mode saldrá con exit 0, así que no continuará aquí
    fi

    banner
    check_root "$@"
    detect_os
    ensure_core_packages

    if [[ -z "$SELECTED_LAYOUT" ]]; then
        select_keyboard_layout
    else
        info "Distribución especificada por parámetro: ${BOLD}${SELECTED_LAYOUT}${NC}"
        if [[ -n "$SELECTED_VARIANT" ]]; then
            info "Variante especificada por parámetro: ${BOLD}${SELECTED_VARIANT}${NC}"
        fi
    fi

    configure_language_and_locales
    apply_keyboard_configuration
    verify_status
    prompt_reboot
}

list_xkb_layouts() {
    echo -e "${BOLD}Distribuciones XKB disponibles en el sistema:${NC}"
    if command -v localectl &>/dev/null; then
        localectl list-x11-keymap-layouts 2>/dev/null || echo "No se pudieron listar los layouts."
    else
        # Fallback: leer directamente del base.lst
        local xkb_base="/usr/share/X11/xkb/rules/base.lst"
        if [[ -f "$xkb_base" ]]; then
            awk '/^! layout/{flag=1; next} /^!/{flag=0} flag && NF>=2 {print $1}' "$xkb_base" | sort -u | head -50
        else
            echo "No encontrado $xkb_base"
        fi
    fi
}

main "$@"