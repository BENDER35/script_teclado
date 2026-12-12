# Mirror Status
- GitHub: https://github.com/BENDER35/script_teclado
- GitLab: https://gitlab.com/BENDER_5000/script_teclado

This project is mirrored between GitHub and GitLab for backup and accessibility.


A Bash-automated script designed to select and configure the default keyboard layout on GNU/Linux Debian family distributions (**Debian GNU/Linux**, **Ubuntu**, **Deepin** and derivatives). If keyboard packages or associated language packages for the selected layout are not installed, the script automatically detects, downloads and installs them, applying changes at system level and offering the user the option to restart the computer to consolidate the modifications.

---

## 📋 Key Features

- **Multi-Distribution Compatibility**: Designed and tested specifically for:
  - **Debian** (versions 10, 11, 12 and testing).
  - **Ubuntu** (20.04 LTS, 22.04 LTS, 24.04 LTS, 26.04 LTS and official derivatives: Kubuntu, Xubuntu, Lubuntu, etc.).
  - **Deepin OS** (Deepin 20, Deepin 23 and DDE).
  - Other Debian-based derivatives (Linux Mint, Pop!_OS, Zorin OS, Elementary OS).
- **Automatic Distribution Detection**: Identifies the system family via `/etc/os-release` and adapts the language package installation strategy.
- **Intelligent Language Package Management**:
  - On **Ubuntu**: Detects and installs corresponding translation packages (`language-pack-<lang>`, `language-pack-gnome-<lang>`).
  - On **Debian and Deepin**: Detects and installs localization task packages (`task-<lang>`, `task-<lang>-desktop`) and spelling dictionaries (`hunspell-<lang>`).
  - On all: Ensures presence of `locales`, enables UTF-8 locale in `/etc/locale.gen` and runs `locale-gen`.
- **Easy-To-Use Interactive Menu**:
  - Direct access to most frequent keyboard layouts (Spanish Spain, Spanish Latinoamerica, US English, UK English, French, German, Portuguese Brazil/Portugal, Italian).
  - Integrated search engine over the system's XKB database (`/usr/share/X11/xkb/rules/base.lst`).
  - Variant selection option (e.g., *nodeadkeys*, *mac*, *dvorak*, etc.).
- **Full Persistence Across All System Layers**:
  - Modifies `/etc/default/keyboard` creating automatic timestamped backup.
  - Synchronizes with `localectl set-x11-keymap` (systemd).
  - Registers options in the Debconf database (`debconf-set-selections`) and reconfigures `keyboard-configuration`.
  - Hot-reload console maps with `setupcon` and input events with `udevadm`.
- **Non-Interactive Support (CLI Flags)**: Allows automation in unattended deployments (Ansible, Cloud-Init, Bash scripts, etc.).
- **Final Restart Request**: Clearly asks if the user wants to immediately restart the system or postpone it.

---

## ⚙️ Prerequisites

1. Debian-based operating system (Debian, Ubuntu, Deepin).
2. Internet connection (to download language packages if not previously installed).
3. Administrator privileges (`root` or user with `sudo` rights).

---

## 🚀 Quick Installation and Usage

### 1. Clone or download the repository

Navigate to the directory where the script is located:

```bash
cd /home/bender/Descargas/script_teclado
```

### 2. Grant execution permissions

```bash
chmod +x configurar_teclado.sh
```

### 3. Run the script

#### Interactive Mode (Recommended)

Run with administrator privileges:

```bash
sudo ./configurar_teclado.sh
```

The script will display a guided menu:

```text
=============================================================================
    CONFIGURADOR UNIVERSAL DE TECLADO E IDIOMA
    Compatibility: Debian | Ubuntu | Deepin | Derivados
=============================================================================

==> Detecting Operating System...
[INFO] Detected distribution : Ubuntu (ubuntu 26.04)
[✔ SUCCESS] Distribution compatible with APT/debconf package system.

==> Verifying keyboard system dependencies...
[✔ SUCCESS] All basic keyboard packages are installed.

==> Keyboard Distribution Selection
Select the keyboard map you want to set as default:

  1) Spanish (Spain - 'es')
  2) Spanish (Latin America - 'latam')
  3) English (United States / US - 'us')
  4) English (United Kingdom / UK - 'gb')
  5) French (France - 'fr')
  6) German (Germany - 'de')
  7) Portuguese (Brazil - 'br')
  8) Portuguese (Portugal - 'pt')
  9) Italian (Italy - 'it')
  10) Search in the complete system list (XKB)
  11) Manually enter code (ej. 'es', 'latam', 'us', 'fr', 'de')
  0) Exit without making changes

Enter your option [1-11 or 0]:
```

---

## 🛠️ Command-Line Options (Unattended Mode)

The script includes options to be used in provisioning scripts (Ansible, Cloud-Init, Bash scripts, etc.):

| Option | Argument | Description |
|---|---|---|
| `-l`, `--layout` | `<code>` | Keyboard layout code (e.g.: `es`, `latam`, `us`, `de`, `fr`). |
| `-v`, `--variant` | `<variant>` | Keyboard variant (e.g.: `nodeadkeys`, `mac`, `dvorak`). |
| `-r`, `--reboot` | *(None)* | Automatically restarts the computer after applying changes without asking. |
| `-n`, `--no-reboot` | *(None)* | Does not restart the system nor perform the interactive restart question. |
| `-d`, `--dry-run` | *(None)* | Shows what changes would be made without actually applying them (simulation mode). |
| `-L`, `--list-layouts` | *(None)* | Lists all available XKB keyboard layouts. |
| `-h`, `--help` | *(None)* | Shows this help menu and exits. |
| `-V`, `--version` | *(None)* | Shows the script version. |

### Usage examples with parameters:

Configure Spanish (Spain) keyboard standard without restarting:
```bash
sudo ./configurar_teclado.sh --layout es -n
```

Configure Latin American Spanish keyboard without dead keys (`nodeadkeys`):
```bash
sudo ./configurar_teclado.sh --layout latam --variant nodeadkeys -n
```

Configure US English keyboard and immediately restart:
```bash
sudo ./configurar_teclado.sh --layout us --reboot
```

---

## 📂 System Files Modified

The script acts on the key points of GNU/Linux input and language configuration:

1. **`/etc/default/keyboard`**: Central keyboard configuration file in Debian/Ubuntu/Deepin (read by `console-setup` and X11/Wayland). The script generates a backup before modifying it (`/etc/default/keyboard.bak.<date_time>`).
2. **`/etc/locale.gen`**: Enables the line corresponding to the selected language's UTF-8 encoding (e.g. `es_ES.UTF-8 UTF-8`).
3. **Debconf database**: Updates the `keyboard-configuration` template questions (`keyboard-configuration/layoutcode`, `variantcode`, `modelcode`).
4. **systemd-localed Configuration**: Runs `localectl set-x11-keymap` to maintain synchronization with modern systemd standards.

---

## 🔍 Checking the Configuration

To check the active keyboard configuration at any time in the system, execute:

```bash
# Check the state according to systemd
localectl status

# Check the system configuration file
cat /etc/default/keyboard

# List generated locales in the system
locale -a
```

---

## 📖 Supplementary Didactic Documentation

For an exhaustive explanation of how the Linux keyboard subsystem internally works, the architectural differences between Debian, Ubuntu and Deepin, and a line-by-line pedagogical breakdown of the code, consult the didactic guide:

👉 **[GUIA_DIDACTICA.md](GUIA_DIDACTICA.md)**

---

## 📄 License

This project is available under the free **MIT** license. Feel free to use, modify and distribute it for educational or professional purposes.

## Uso en Windows

- **WSL2 (recomendado):** `wsl --install`, después abre Ubuntu y ejecuta los scripts `.sh` como en Linux.
- **PowerShell nativo:** los scripts de espejo tienen versión `.ps1` en `scripts/`:

```powershell
$env:GITLAB_TOKEN = "tu-token-de-gitlab"
.\scripts\mirror-to-gitlab.ps1
$env:GH_TOKEN = "tu-token-de-github"
.\scripts\mirror-to-github.ps1
```

- Si el script principal solo existe en Bash, ejecútalo desde WSL o Git Bash.


## Uso en Android

- **Termux (recomendado):** instala Termux desde F-Droid y ejecuta `pkg update && pkg install git openssh`; después clona el repositorio con `git clone <url>`.
- **Scripts de espejo para Termux:** están en `scripts/` con el sufijo `.termux.sh`:

```bash
export GITLAB_TOKEN="tu-token-de-gitlab"
./scripts/mirror-to-gitlab.termux.sh
export GH_TOKEN="tu-token-de-github"
./scripts/mirror-to-github.termux.sh
```

- Los scripts `.sh` originales también funcionan en Termux. Si alguna herramienta requiere escritorio, usa `proot-distro install ubuntu`.


## Versión Windows (.NET)

El espejo también está implementado en C#/.NET 10 en `dotnet/MirrorNet`:

```powershell
cd dotnet\MirrorNet
dotnet publish -c Release -r win-x64 --self-contained false
$env:GITLAB_TOKEN = "tu-token-de-gitlab"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=gitlab
$env:GH_TOKEN = "tu-token-de-github"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=github
```

Los repositorios de destino ya vienen configurados en `mirror.json`; también puedes indicarlos con `--repo=owner/name.git`.

<!-- PLATAFORMAS:INICIO -->
## Plataformas: Windows · Android (APK) · Termux y espejo GitHub <-> GitLab

| Plataforma | Versión en este repo | Uso |
|---|---|---|
| Linux | Programa principal del repo (`configurar_teclado.sh`) | Ejecuta el programa como indica el README principal |
| Windows | `windows/script-teclado.cmd` / `windows/script-teclado.ps1` | `powershell -ExecutionPolicy Bypass -File windows\script-teclado.ps1 --list` · `windows\script-teclado.cmd` |
| Android (APK) | `android/script-teclado.apk` (WebView + puente a Termux) | Instala el APK y pulsa «Ejecutar en Termux» (requiere Termux de F-Droid) |
| Termux | `termux/script-teclado.sh` | `bash termux/script-teclado.sh --install` · `bash termux/script-teclado.sh --list` · `bash termux/script-teclado.sh --run 1` |

- **Espejo bidireccional automático:** GitHub: https://github.com/BENDER35/script_teclado · GitLab: https://gitlab.com/BENDER_5000/script_teclado
- GitLab → GitHub: *push mirror* nativo de GitLab (Settings → Repository → Mirroring) + respaldo `mirror-pull-gitlab.yml`.
- GitHub → GitLab: workflow `mirror-to-gitlab.yml` + `scripts/mirror.sh --to gitlab` (sin `--force`; si diverge, avisa).
- Verificar sin escribir: `bash scripts/mirror.sh --to gitlab --verify` y `bash scripts/mirror.sh --to github --verify`.
- Detalle completo y comandos de compilación: [`PLATAFORMAS.md`](PLATAFORMAS.md).
<!-- PLATAFORMAS:FIN -->
