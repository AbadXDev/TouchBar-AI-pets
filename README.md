# TouchBar AI Pets ✨

Mascotas de IA en pixel art en la Touch Bar de tu MacBook Pro: te muestran qué está haciendo cada IA sin abrir el chat.

![Trabajando](assets/touchbar-trabajando.jpg)
![Listo](assets/touchbar-listo.jpg)

## Las mascotas

| Mascota | IA | Cómo se detecta |
|---|---|---|
| 🧁 **Muse** (crema con chispita) | Muse (Meta AI) | Estado real desde `state.json` (ver abajo) |
| 🌀 **Codex** (verde con remolino) | ChatGPT / Codex (OpenAI) | App abierta y al frente |
| 🧊 **Cursor** (cubo gris) | Cursor | App abierta y al frente |

En modo **Automática** la Touch Bar muestra la mascota de la IA que está en uso: Muse manda cuando está trabajando, esperando o recién terminó; si no, aparece la IA que tengas al frente. También puedes fijar una mascota desde el menú de la barra de menú.

## Estados

- **Listo** — esperando
- **Trabajando…** — en una tarea (con cronómetro en el caso de Muse)
- **Te necesito** — espera tu respuesta o un permiso
- **¡Listo!** — terminó (con confeti 🎉)

Tocar la mascota en la Touch Bar trae al frente la app de esa IA.

## Instalación

```bash
./install.sh          # compila, instala el arranque automático y la abre
./install.sh --uninstall
```

Requiere un MacBook Pro con Touch Bar (13" con M1/M2) y las herramientas de línea de comandos de Xcode (`swiftc`). Sin Touch Bar, la mascota vive en la barra de menú.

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

**English:** Pixel-art AI pets (Muse, Codex, Cursor) living in your MacBook's Touch Bar, showing what each AI is doing — idle, working, needs you, or done. Auto-detects which AI app is in use. Build with `./install.sh`.

## Créditos

Inspirado en [touchbar-claude](https://github.com/nokzon/touchbar-claude) de **nokzon** (este repo es un fork). La implementación de TouchBar AI Pets —mascotas múltiples, detección automática, icono y textos en español— es de **AbadXDev**.

Licencia MIT.
