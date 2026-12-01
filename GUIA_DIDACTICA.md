# 📚 Guide: Keyboard, Language and Packaging Management in Debian, Ubuntu and Deepin

---

## 🎯 Learning Objectives

Upon completion of the study of this guide and the script [`configurar_teclado.sh`](configurar_teclado.sh), the student or system administrator will be able to:

1. **Understand the Linux keyboard input flow**: from physical hardware keypress in the kernel to interpretation in the TTY console and graphical environments (X11 / Wayland).
2. **Understand the *locales* system and internationalization (i18n)**: locale generation, UTF-8 encoding and environment variables.
3. **Recognize the structural differences between Debian, Ubuntu and Deepin distributions**: language package management (`language-pack-*` vs `task-*`).
4. **Master system configuration tools**: `/etc/default/keyboard`, `localectl` (systemd), `setupcon`, `debconf-set-selections`, `dpkg-reconfigure` and `udevadm`.
5. **Analyze good Bash programming practices**: error handling (`set -uo pipefail`), idempotent privilege elevation, modularity by functions, dynamic menus and non-interactive integration.

---

## 🧭 1. Theoretical Foundations: The Linux Input Subsystem

Configuring a keyboard in a modern GNU/Linux operating system is not merely changing a graphical interface option; it involves coordinating multiple operating system layers to ensure the change is consistent across the rescue console, the login screen and the user's graphical session.

### 1.1. The Linux Input Stack

```
[ Teclado Físico ]
       │
       ▼ (Envía Scancodes)
[ Kernel Linux: Driver HID / AT ]
       │
       ▼ (Traduce a Keycodes de Linux via evdev: /dev/input/event*)
  ┌────┴───────────────────────────────┐
  │                                    │
  ▼ (Consola Virtual TTY)              ▼ (Servidor Gráfico: X11 / Wayland)
[ console-setup / setupcon ]        [ libinput / XKB (X Keyboard Extension) ]
  │                                    │
  ▼                                    ▼
[ Mapas en /etc/console-setup ]     [ /usr/share/X11/xkb / localectl ]
  │                                    │
  └──────────────────┬─────────────────┘
                     ▼
           [ /etc/default/keyboard ]
        (System Truth File)
```

1. **Keypress (Scancode)**: The keyboard's microcontroller sends a binary numeric code (*scancode*) to the computer's USB or PS/2 baseboard controller.
2. **Kernel Event Handler (`evdev`)**: The kernel converts the *scancode* into a universal Linux *keycode* (for example, the physical key that produces the letter 'Q' or 'A').
3. **Pure Text Console (TTY Virtual Consoles, `tty1`-`tty6`)**: Uses the `console-setup` service. The script runs `setupcon`, which compiles a console map into binary (`/etc/console-setup/cached_UTF-8_del.kmap.gz`) to interpret characters with tildes, umlauts and special characters without a graphical interface.
4. **Graphical Environment (X11 / Wayland)**: Uses the **XKB (X Keyboard Extension)** extension. XKB rules reside in `/usr/share/X11/xkb/rules/base.lst`. XKB is responsible for:
   - **Model**: The physical keyboard type (e.g. `pc105` for 105 standard keys).
   - **Layout**: The language map (e.g. `es` for Spain, `latam` for Latinoamerica, `us` for US).
   - **Variant**: Base map modifications (e.g. `nodeadkeys` for programmers who don't want dead keys for accents, or `dvorak`).
   - **Options**: Modifiers (e.g. swap Alt and Ctrl, Compose key, etc.).

---

## 🌐 2. Localization (l10n) and Internationalization (i18n)

### 2.1. What is a *Locale*?

A *locale* defines the cultural and linguistic preferences of the system: error message language, alphabetical ordering, date/time format, decimal separator and monetary symbols.

Standard nomenclature follows the POSIX standard:
$$\text{language}\_\text{COUNTRY}.\text{ENCODING}$$

Example: `es_ES.UTF-8`
- `es`: Spanish language (ISO 639-1).
- `ES`: Spain country (ISO 3166-1).
- `UTF-8`: Unicode 8-bit character encoding.

### 2.2. How *Locales* are Generated and Configured

1. **File `/etc/locale.gen`**: A master list of all locales possibly supported by `glibc`. Uncommented lines indicate which locales should be compiled.
2. **Command `locale-gen`**: Reads `/etc/locale.gen`, compiles character binary tables and stores them in `/usr/lib/locale/locale-archive`.
3. **File `/etc/default/locale`**: Stores the global `LANG` environment variable read by processes during system startup.

---

## ⚖️ 3. Comparativa: Debian vs Ubuntu vs Deepin

Although the three distributions share the same root (`dpkg` and `apt`), there are essential differences in how they package and distribute language and translation packages:

| Characteristic | Debian GNU/Linux | Ubuntu Linux | Deepin OS (DDE) |
|---|---|---|---|
| **System Base** | Original upstream | Derived from Debian | Derived from Debian stable |
| **Keyboard Configuration** | `/etc/default/keyboard` and `console-setup` | `/etc/default/keyboard` and `systemd-localed` | `/etc/default/keyboard` + dde-daemon |
| **Desktop Language Packages** | `task-<language>` and `task-<language>-desktop` metapackages | Modular packages `language-pack-<code>` and `language-pack-gnome-<code>` | `task-<language>`, locales and DDE translation modules |
| **Spellcheck Dictionaries** | `hunspell-<language>`, `aspell-<language>` | Integrated or dependent on `language-pack-*` | `hunspell-<language>` |
| **Service Management** | `systemd` | `systemd` | `systemd` |

### Why does our script handle this adaptively?
If the script blindly ran `apt-get install language-pack-es` on Debian or Deepin, the package manager would fail with error `E: No se ha podido localizar el paquete language-pack-es`, since that package is exclusive to Canonical's Ubuntu repositories.

Therefore, the script:
1. Detects the distribution by reading `/etc/os-release`.
2. Inspects the real availability of the package in local repositories using `apt-cache show <package>`.
3. Applies the correct packages according to the detected operating system.

---

## 🔬 4. Didactic Breakdown of the Script Step by Step

Below is a detailed analysis of each functional block of the script [`configurar_teclado.sh`](configurar_teclado.sh).

### 4.1. Secure Execution Environment Configuration

```bash
set -uo pipefail
```
- `-u` (*nounset*): If the script attempts to read an undefined variable, it immediately stops execution instead of continuing with null values, avoiding erratic behavior.
- `-o pipefail`: In a pipeline (`command1 | command2`), if `command1` fails, the pipeline's exit code will be `command1`'s error code, preventing a failure from being hidden.

### 4.2. Automatic Privilege Elevation

```bash
check_root() {
    if [[ $EUID -ne 0 ]]; then
        if command -v sudo &>/dev/null; then
            warn "This script requires administrator privileges (root)."
            info "Attempting to elevate permissions via sudo..."
            exec sudo bash "$0" "$@"
        else
            error "This script must be run as root or with sudo."
            exit 1
        fi
    fi
}
```
- `$EUID`: Internal shell variable that stores the effective user ID (0 for `root`).
- `exec sudo bash "$0" "$@"`: Replaces the current shell process with an elevated instance via `sudo`, conserving all originally passed arguments (`"$@"`).

### 4.3. Intelligent Operating System Detection

```bash
source /etc/os-release
DISTRO_ID="${ID:-unknown}"
DISTRO_NAME="${NAME:-Linux}"
DISTRO_LIKE="${ID_LIKE:-}"
```
`/etc/os-release` is the modern (*systemd/freedesktop*) standard for identifying Linux systems. Upon `source`, variables such as are exported:
- `ID`: `ubuntu`, `debian`, `deepin`.
- `ID_LIKE`: In derived systems like Linux Mint, `ID=linuxmint` but `ID_LIKE="ubuntu debian"`. This allows the script to recognize any compatible derivative.

### 4.4. Basic Dependencies Check and Download

```bash
local core_pkgs=("keyboard-configuration" "console-setup" "xkb-data" "locales")
for pkg in "${core_pkgs[@]}"; do
    if ! dpkg -s "$pkg" &>/dev/null; then
        pkgs_needed+=("$pkg")
    fi
done
```
- `dpkg -s <package>`: Queries the package state in the Debian database (`/var/lib/dpkg/status`) without requiring internet connection.
- If any are missing (e.g., in minimal Debian installations or LXC/Docker containers), `DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends` is executed so installation does not stop with interactive debconf questions.

### 4.5. Dynamic Search in the XKB Database

```bash
search_xkb_layouts() {
    ...
    local xkb_base="/usr/share/X11/xkb/rules/base.lst"
    results=($(awk '/^! layout/{flag=1; next} /^!/{flag=0} flag && NF>=2 {print $1":"$0}' "$xkb_base" | grep -i "$term" | head -n 25 || true))
    ...
}
```
The file `/usr/share/X11/xkb/rules/base.lst` contains the canonical table of XKB distributions and variants. Using an `awk` and `grep` filter, the script allows the user to search for any keyboard in the world (such as Arabic, Ukrainian, Japanese or dvorak) without being limited to a rigid predefined list.

### 4.6. Language Mapping, Locales and Specific Packages

```bash
case "$SELECTED_LAYOUT" in
    es)    lang_code="es"; locale_code="es_ES.UTF-8"; debian_task="task-spanish"; ... ;;
    latam) lang_code="es"; locale_code="es_MX.UTF-8"; debian_task="task-spanish"; ... ;;
    us)    lang_code="en"; locale_code="en_US.UTF-8"; debian_task="task-english"; ... ;;
    ...
```

Once the keyboard is identified, three actions are performed:
1. **Verify `/etc/locale.gen`**: If the line corresponding to `es_ES.UTF-8` is commented with `#`, it is uncommented using `sed -i "s/^#\s*\(${locale_code}.*\)/\1/" /etc/locale.gen`. Then `locale-gen` is invoked.
2. **On Ubuntu**: `language-pack-${lang_code}` and `language-pack-gnome-${lang_code}` are installed.
3. **On Debian / Deepin**: `task-${debian_task}`, `task-${debian_task}-desktop` and `hunspell-${lang_code}` dictionaries are installed.

### 4.7. Persistence and System-Level Application

To ensure the configuration survives reboots and works in all environments, the script applies changes in 4 levels:

```bash
# 1. Backup and write /etc/default/keyboard
cp "$kbd_file" "${kbd_file}.bak.${timestamp}"
cat > "$kbd_file" << EOF
XKBMODEL="pc105"
XKBLAYOUT="${layout}"
XKBVARIANT="${variant}"
XKBOPTIONS=""
BACKSPACE="guess"
EOF

# 2. Notify systemd-localed
localectl set-x11-keymap "$layout" "pc105" "$variant" ""

# 3. Register responses in Debconf
debconf-set-selections << EOF
keyboard-configuration keyboard-configuration/layoutcode string ${layout}
keyboard-configuration keyboard-configuration/variantcode string ${variant}
EOF
dpkg-reconfigure -f noninteractive keyboard-configuration

# 4. Real-time reload
setupcon -k --force
udevadm trigger --subsystem-match=input --action=change
```

- **`localectl`**: Interacts via D-Bus with the `systemd-localed` daemon, informing the system display manager and display managers (GDM, LightDM, SDDM, Deepin Greeter) about the keymap.
- **`debconf-set-selections` and `dpkg-reconfigure`**: If the `keyboard-configuration` package is later updated via `apt-get upgrade`, the installer will not ask the user nor overwrite their personalized configuration, since the answer was memorized in the Debconf database.
- **`setupcon -k --force`**: Immediately forces the keyboard map reload on Linux virtual consoles without touching the screen font (`-k`: *keyboard-only*).
- **`udevadm trigger`**: Notifies the kernel's `udev` subsystem that input devices have changed their properties, applying XKB maps to connected hot-plug USB keyboards.

### 4.8. System Reboot Consultation

```bash
read -rp "Do you want to restart the computer now? [s/N]: " resp
case "$resp" in
    [sS]|[yY]|[sS][iI]|[yY][eE][sS])
        info "Restarting the system in 2 seconds... Goodbye!"
        sleep 2
        systemctl reboot || shutdown -r now
        ;;
    *)
        info "Restart postponed."
        ...
        ;;
esac
```
The script accepts affirmative response variants in both Spanish (`s`, `si`, `S`, `SI`) and English (`y`, `yes`, `Y`, `YES`), offering a safe and clean restart via `systemctl reboot`.

---

## 🔄 5. Script Flow Diagram

```mermaid
flowchart TD
    Inicio([Inicio de la ejecución]) --> CheckRoot{¿Tiene privilegios de root?}
    CheckRoot -- No --> Elevate[Intentar elevar con sudo] --> CheckRoot
    CheckRoot -- Sí --> DetectOS[Detectar OS en /etc/os-release]
    
    DetectOS --> ValidaOS{¿Es Debian / Ubuntu / Deepin?}
    ValidaOS -- No --> ConfirmForce{¿Forzar ejecución?}
    ConfirmForce -- No --> FinAbort([Abortar script])
    ConfirmForce -- Sí --> CheckCore[Verificar paquetes base]
    ValidaOS -- Sí --> CheckCore
    
    CheckCore --> CoreMissing{¿Faltan herramientas?}
    CoreMissing -- Sí --> InstallCore[Instalar keyboard-config, locales, xkb-data]
    CoreMissing -- No --> LayoutInput{¿Layout pasado por CLI?}
    InstallCore --> LayoutInput
    
    LayoutInput -- No --> ShowMenu[Mostrar menú interactivo de layouts]
    ShowMenu --> ReadChoice[Leer selección del usuario]
    ReadChoice --> SelectVariant[Seleccionar variante opcional]
    LayoutInput -- Sí --> SelectVariant
    
    SelectVariant --> GenLocale[Habilitar y generar locale UTF-8]
    GenLocale --> DistroBranch{Distribución detectada}
    
    DistroBranch -- Ubuntu --> InstallUbuntu[Instalar language-pack-* si faltan]
    DistroBranch -- Debian / Deepin --> InstallDebian[Instalar task-* y hunspell-* si faltan]
    
    InstallUbuntu --> ApplyKbd[Actualizar /etc/default/keyboard]
    InstallDebian --> ApplyKbd
    
    ApplyKbd --> SyncSystemd[Sincronizar localectl]
    SyncSystemd --> SyncDebconf[Actualizar base de datos debconf]
    SyncDebconf --> ReloadLive[setupcon + udevadm + setxkbmap]
    ReloadLive --> ShowStatus[Mostrar estado final]
    
    ShowStatus --> AskReboot{¿Reiniciar equipo?}
    AskReboot -- Sí --> RebootSystem[systemctl reboot]
    AskReboot -- No --> Done([Fin exitoso])
```

---

## 🧪 6. Student Practical Laboratories and Workshops

### Laboratory 1: Live Keyboard Inspection
1. Open a terminal and consult the current `localectl` configuration:
   ```bash
   localectl status
   ```
2. Inspect the current variables in the system file:
   ```bash
   cat /etc/default/keyboard
   ```
3. Non-interactively change the keyboard to Spanish with `nodeadkeys` variant without restarting:
   ```bash
   sudo ./configurar_teclado.sh --layout es --variant nodeadkeys -n
   ```
4. Verify that `/etc/default/keyboard` reflects `XKBVARIANT="nodeadkeys"`.

### Laboratory 2: Locales Verification
1. Verify which locales are currently generated on your machine:
   ```bash
   locale -a
   ```
2. Run the script selecting option 5 (French - `fr`).
3. Verify that the locale `fr_FR.utf8` has been automatically generated in the system by running `locale -a` again.

### Laboratory 3: Bash Execution Trace Debugging
To understand how the kernel and interpreter execute each instruction in real time:
```bash
sudo bash -x ./configurar_teclado.sh --help
```
Observe how each `if` condition is evaluated, each function call and the variable passing.

---

## ❓ 7. Frequently Asked Questions and Troubleshooting

### 1. Why does my open graphical application still use the old map before restarting?
Graphical applications already open (such as browsers or terminals inside GNOME or DDE) maintain an associated keyboard mapping buffer in memory linked to the existing X11/Wayland session. Although `setxkbmap` updates the active X11 session, Wayland compositors and desktop daemons completely reload their resources when a new session is started or the computer is restarted.

### 2. What happens if I run the script in a Docker container or WSL?
In Docker containers or WSL (Windows Subsystem for Linux) environments, `systemctl reboot` or `udevadm` may emit warnings due to the absence of a real `systemd` PID 1 process or direct physical input hardware. The script captures these cases with `|| true` to avoid interrupting execution, ensuring that `/etc/default/keyboard` configuration files and *locales* are written correctly.

### 3. How can I restore a previous keyboard configuration?
The script automatically generates a backup copy with date and time every time it runs, for example:
`/etc/default/keyboard.bak.20260922_201945`

To manually restore a previous copy:
```bash
sudo cp /etc/default/keyboard.bak.<date_time> /etc/default/keyboard
sudo setupcon -k --force
```

---

## 🏆 Key Administrator Commands Summary

| Command | Function |
|---|---|
| `localectl status` | Shows the keyboard state and regional configuration in systemd. |
| `localectl list-x11-keymap-layouts` | Lists all available X11 distributions in the system. |
| `localectl list-x11-keymap-variants <layout>` | Lists the variants of a specific distribution. |
| `cat /etc/default/keyboard` | Shows the canonical configuration in Debian/Ubuntu/Deepin. |
| `sudo dpkg-reconfigure keyboard-configuration` | Native interactive assistant for Debian/Ubuntu. |
| `sudo setupcon -k --force` | Immediately applies maps to the kernel's virtual consoles. |
| `locale -a` | Lists all compiled and available locales in the system. |

## Apéndice: Windows

1. Instala WSL2 con `wsl --install` y trabaja desde la distro Ubuntu.
2. Para sincronizar espejos desde PowerShell, define `GITLAB_TOKEN` o `GH_TOKEN` y ejecuta el `.ps1` correspondiente en `scripts/`.
3. Comprueba el resultado con `git status` y con `git ls-remote` en ambas plataformas.


## Apéndice: Android

1. Instala Termux desde F-Droid (no desde Google Play) y ejecuta `pkg update && pkg install git openssh`.
2. Clona el repositorio y entra en él: `git clone <url> && cd <repo>`.
3. Para sincronizar espejos desde el móvil, define `GITLAB_TOKEN` o `GH_TOKEN` y ejecuta `scripts/mirror-to-gitlab.termux.sh` o `scripts/mirror-to-github.termux.sh`.
4. Verifica con `git status`, `git ls-remote` y comprobando que los cambios aparecen en la otra plataforma.


## Apéndice: versión Windows (.NET)

1. Instala el SDK de .NET 10 y abre PowerShell en `dotnet/MirrorNet`.
2. Compila con `dotnet publish -c Release -r win-x64 --self-contained false`.
3. Define `GITLAB_TOKEN` o `GH_TOKEN` y ejecuta `MirrorNet.exe --to=gitlab` o `--to=github`.
4. El programa comprueba cada código de salida de `git` y avisa si falla algo.
