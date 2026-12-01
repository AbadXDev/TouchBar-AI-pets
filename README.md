<p align="center">
  🌐 <strong>Español</strong> · <a href="README.en.md">English</a>
</p>

<p align="center">
  <img src="assets/icon.png" width="160" alt="TouchBar AI Pets">
</p>

<h1 align="center">TouchBar AI Pets ✨</h1>

<p align="center"><strong>By AbadXDev</strong></p>

Mascotas de IA en pixel art en la Touch Bar de tu MacBook Pro: te muestran qué está haciendo cada IA sin abrir el chat.

<p align="center">🌐 <strong>Bilingüe:</strong> la interfaz sigue automáticamente el idioma de tu Mac — español o inglés. También puedes elegirlo por app en Ajustes del Sistema → General → Idioma y región.</p>

### Codex

![Codex listo](assets/codex-idle.png)
![Codex trabajando](assets/codex-working.png)
![Codex te necesita](assets/codex-waiting.png)
![Codex tarea terminada](assets/codex-done.png)

### Claude

![Claude listo](assets/claude-idle.png)
![Claude trabajando](assets/claude-working.png)
![Claude te necesita](assets/claude-waiting.png)
![Claude tarea terminada](assets/claude-done.png)

### Grok Build

![Grok Build listo](assets/cursor-idle.png)
![Grok Build trabajando](assets/cursor-working.png)
![Grok Build te necesita](assets/cursor-waiting.png)
![Grok Build tarea terminada](assets/cursor-done.png)

### Muse

![Muse listo](assets/muse-idle.png)
![Muse trabajando](assets/muse-working.png)
![Muse te necesita](assets/muse-waiting.png)
![Muse tarea terminada](assets/muse-done.png)

## Las mascotas

| Mascota | IA | Cómo se detecta |
|---|---|---|
| 🧁 **Muse** (crema con chispita) | Muse (Meta AI) | Estado real desde `state.json` (ver abajo) |
| ✳️ **Claude** (arcilla con asterisco) | Claude / Claude Code (Anthropic) | App abierta y, con la integración de Claude Code incluida en este repo, estado real de Claude Code |
| 🌀 **Codex** (verde con remolino) | ChatGPT / Codex (OpenAI) | App abierta y al frente |
| 🧊 **Grok Build** (cubo gris) | Grok Build (antes Cursor) | App abierta y al frente |

En modo **Automática**, la Touch Bar muestra la mascota de la IA que está en uso: la IA que uses manda cuando está trabajando, esperando o cuando recién terminó; si no, aparece la IA que tengas al frente. También puedes fijar una mascota desde el menú de la barra de menú.

## Estados

- **Listo** — esperando
- **Trabajando…** — en una tarea (con cronómetro en el caso de Muse)
- **Te necesito** — espera tu respuesta o un permiso
- **¡Listo!** — terminó (con confeti 🎉)

Tocar la mascota en la Touch Bar trae al frente la app de esa IA. Y si la **mantienes presionada**, muestra más detalles de esa IA: en Muse, la tarea en curso y el tiempo; en Claude, el modelo, el contexto usado y los límites (con la integración de Claude Code incluida en este repo) o sus sesiones activas; en Codex y Grok Build, si la app está al frente o en segundo plano. Vuelve sola a los 8 segundos.

## Descargar e instalar (recomendado)

Descarga el instalador desde [Releases](https://github.com/AbadXDev/TouchBar-AI-pets/releases/latest) (`TouchBar-AI-Pets-<versión>.pkg`), ábrelo y sigue los pasos: instala la app en Aplicaciones, deja el arranque automático y la abre. Si tu Mac no tiene Touch Bar, el instalador te lo dice y no instala nada.

> El instalador no está notarizado por Apple, así que la primera vez macOS puede bloquearlo: haz clic derecho sobre el `.pkg` → **Abrir**, o ve a Ajustes del Sistema → Privacidad y seguridad → **Abrir de todos modos**.

## Instalación desde el código

```bash
./install.sh          # compila, instala el arranque automático y la abre
./install.sh --uninstall
./build-pkg.sh        # genera el instalador .pkg
```

Requiere un MacBook Pro con Touch Bar (ver la lista de compatibles abajo) y las herramientas de línea de comandos de Xcode (`swiftc`). Si tu Mac no tiene Touch Bar, el instalador te lo dice y no instala nada: sin Touch Bar, esta app no tiene gracia.

## Mac compatibles (todos los que tienen Touch Bar)

La Touch Bar solo existió en estos MacBook Pro (ningún MacBook Air la tuvo):

| Modelo | Años | Chip |
|---|---|---|
| MacBook Pro 13" (4 puertos Thunderbolt 3) | 2016–2020 | Intel |
| MacBook Pro 13" (2 puertos Thunderbolt 3) | 2019–2020 | Intel |
| MacBook Pro 15" | 2016–2019 | Intel |
| MacBook Pro 16" | 2019 | Intel |
| MacBook Pro 13" | 2020 | Apple M1 |
| MacBook Pro 13" | 2022 | Apple M2 |

Ojo: el MacBook Pro 13" de 2 puertos de 2016 y 2017 **no** tiene Touch Bar (trae teclas de función), y ningún modelo de 2021 en adelante la trae, salvo el 13" con M2 de 2022, que fue el último. La app es universal (Intel + Apple Silicon) y pide macOS 11 o superior, así que corre en todos los de la tabla.

## Integración con Claude Code (detalles reales)

La mascota de Claude muestra el estado real de **Claude Code** (modelo, contexto usado, tokens escritos y límites de uso) si instalas la integración incluida en `claude-code/`:

```bash
python3 claude-code/install-claude-code-integration.py            # instala statusline + hooks
python3 claude-code/install-claude-code-integration.py --uninstall
```

Fusiona en `~/.claude/settings.json` (con respaldo) un statusline que guarda los datos en `~/.claude/claudebar/status.json` y hooks que registran cada sesión en `~/.claude/claudebar/sessions/`. La app lee esos archivos: en modo Automática, Claude Code manda cuando está trabajando o esperando permiso, y al mantener presionada su mascota ves el modelo, el contexto y los límites. Requiere Claude Code instalado (`curl -fsSL https://claude.ai/install.sh | bash`) y haber iniciado sesión con tu cuenta.

## Estado de Muse

La mascota de Muse lee `~/Library/Application Support/TouchBarMuse/state.json`:

```json
{"state":"working","task":"Compilando el proyecto","since":1795933706}
```

`state` puede ser `idle`, `working`, `waiting` o `done`. El script `musebar.sh` lo escribe por ti:

```bash
./musebar.sh working "Compilando el proyecto"
./musebar.sh done "Proyecto compilado"
```

---

## Créditos

Inspirado en [touchbar-claude](https://github.com/nokzon/touchbar-claude) de **nokzon** (este repo es un fork). La implementación de TouchBar AI Pets —mascotas múltiples, detección automática, icono y textos en español— es de **AbadXDev**.

Licencia MIT.
