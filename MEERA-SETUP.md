# FreeLLMAPI on Meera — free Claude Code setup

Private mirror of [tashfeenahmed/freellmapi](https://github.com/tashfeenahmed/freellmapi) (MIT License, kept as-is)
with a 1-command installer for **Meera's built-in Linux terminal** (also works in plain Termux).

FreeLLMAPI phone par ek local AI server chalata hai jo kai free providers ko jodta hai aur ek provider ki
limit khatam hone par apne aap doosre par switch karta hai. Claude Code isse jud kar free mein chalta hai.

---

## 1. Install — one command

Repo private hai, isliye phone par GitHub se seedha clone karne ke liye login chahiye.
**Sabse aasaan tareeka (bina login):** GitHub par is repo ko kholo → **Code → Download ZIP** → ZIP ko
Meera ke Linux home folder mein extract karo, phir:

```bash
cd ~/god-gifted-freellm-main && bash install-meera.sh
```

Agar phone par GitHub login hai (`gh auth login`), to:

```bash
git clone https://github.com/dipendragupta748-lang/god-gifted-freellm.git ~/god-gifted-freellm && bash ~/god-gifted-freellm/install-meera.sh
```

Installer khud ye sab karta hai (koi command type nahi karni):
packages update → `tur-repo` → alag **Node.js 22** (`$PREFIX/opt/nodejs-22/bin`, global node/npm ko haath nahi lagata) + git →
`~/.zshrc` / `~/.bashrc` permission fix → `npm install --no-audit --no-fund` → dashboard + server build →
commands banata hai → background mein start karke check karta hai.

## 2. Commands

| Command | Kaam |
|---|---|
| `freellmapi-bg` | Background mein start (log: `~/.god-gifted-freellm/freellmapi.log`) |
| `freellmapi` | Foreground mein start (band karne ke liye `Ctrl + C`) |
| `freellmapi-status` | Chal raha hai ya nahi |
| `freellmapi-stop` | Band karo |
| `freellmapi-uninstall` | Hatao (data ka backup `~/freellmapi-data-backup-...` mein rakhta hai). `--with-node22` se Node.js 22 bhi hatega |

## 3. Dashboard setup

1. Phone ke browser mein kholo: **http://localhost:3001**
2. Pehli baar local dashboard account banao.
3. **Keys** → free provider API keys daalo (Groq, OpenRouter, Google Gemini, Cerebras, Mistral ...).
4. **Fallback Chain** mein provider ka order set karo.
5. **Keys** page se **Unified API Key** copy karo.

(Agar build kisi wajah se fail hua ho to dev mode chalta hai: dashboard http://localhost:5173, API http://localhost:3001.)

## 4. Connect Claude Code in Meera

**Meera → Settings → Claude Code → Custom Providers → add (Custom):**

| Field | Value |
|---|---|
| Name | `FreeLLMAPI` |
| Base URL | `http://localhost:3001` |
| API key | Unified API Key (dashboard → Keys) |
| Key mode | Bearer token |

- **Models:** model id type karo (for example `auto`, ya dashboard mein dikhne wala model id) aur **+** button dabao.
- Save karo, phir Claude Code chat ke model picker mein ye model choose karo.

> Base URL mein `/v1` **mat** lagao. Claude Code khud `<Base URL>/v1/messages` call karta hai.
> (`http://localhost:3001/v1` sirf OpenAI-compatible apps ke liye hai.)

Claude Code use karte waqt FreeLLMAPI chalu rehna chahiye (`freellmapi-bg`).

## 5. Update

```bash
cd ~/god-gifted-freellm && git pull --ff-only; bash install-meera.sh
```

## Notes

- Android screen band hone par Linux process rok sakta hai. Zaroorat ho to `pkg install -y termux-api && termux-wake-lock`.
- Storage: lagbhag 1 GB free chahiye.
- Unified API Key aur provider keys kisi ke saath share mat karo.
