<p align="center">
  <img src="docs/athena.svg" width="86" height="86" alt="Athena logo">
</p>

<h1 align="center">Athena 6</h1>
<p align="center">A personal AI workspace for macOS, powered by your local Ollama model.</p>
<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#better-answers">Better answers</a> ·
  <a href="#voice">Voice</a> ·
  <a href="#web-sources">Web sources</a> ·
  <a href="#image-and-video">Image and video</a> ·
  <a href="docs/COMPARISON.md">Comparison with ChatGPT and Claude</a>
</p>

Athena puts chat, voice, documents, writing and visual creation in one browser window on your Mac. Open a document, ask follow-up questions, edit the answer and save a draft. When you return, you can reopen the conversation and download the original file.

**The entire app is [Athena.v6.py](Athena.v6.py).** It includes the interface, a local Python server and SQLite storage. Ollama runs the language model. ComfyUI handles optional image and video generation. You can use local chat without a paid account, a hosted AI API key or any Python packages from pip.

> **Upgrading from v4 or v5?** Stop your old launcher with Control+C, back up the [data folder](#storage-and-privacy) and launch v6. Close older browser tabs. Check for **Athena 6.0** in Settings. Existing chat history, attachments, Memory and preferences are reused. You can keep your installed models.
>
> Previous versions remain available as [v5](Athena.v5.py) and [v4](https://github.com/akginvictus/Athena-ui-AI/blob/451fbc6a25f507a6a19eb6e5a5fc1ee6d3637c31/Athena.v4.py).

## What changed in v6

- **Search and answer in one turn.** Type `/search upcoming exhibitions in Paris` in the chat. Athena retrieves results through Ollama, passes the excerpts to your local model and keeps the source links with the answer.
- **Read a public page.** Try `/read https://ollama.com/`. Only that page is requested. Athena does not follow links automatically.
- **Finish longer answers.** When Ollama signals an output limit, Athena can request up to two continuations and join them in the same message. Stop and Escape still interrupt the reply.

## Quick start

Use a Mac with a recent [Python 3](https://www.python.org/downloads/macos/) installation, [Ollama for Mac](https://ollama.com/download/mac) and a modern browser. Apple silicon is the intended platform. Chrome is the first choice for on-device dictation. The launcher uses the Python standard library. Python 3.11 or newer is recommended.

### 1. Check your model

Open **Terminal**. Run shell commands at the `%` or `$` prompt. If you see Python’s `>>>` prompt, press Control+D first.

```sh
open -a Ollama
python3 --version
ollama list
```

If a local chat model is already installed, go to step 2. Otherwise, one model recognised automatically by this release is the [community Qwen3.5 9B GGUF](https://huggingface.co/mradermacher/Qwen3.5-9B-heretic-v2-GGUF). Review its model card and terms before downloading several gigabytes.

```sh
ollama pull hf.co/mradermacher/Qwen3.5-9B-heretic-v2-GGUF:Q4_K_M
```

You can also install another local chat model and select it under **Settings → Local model**. Automatic selection prefers the original Qwen tag above, then its default tag, then `athena`. Model entries marked as cloud-hosted are excluded. For pictures, use a local model that reports vision support.

### 2. Start the app

[Download Athena.v6.py](https://github.com/akginvictus/Athena-ui-AI/raw/refs/heads/main/Athena.v6.py) into Downloads, then run this command.

```sh
python3 "$HOME/Downloads/Athena.v6.py"
```

Alternatively, clone the repository.

```sh
git clone https://github.com/akginvictus/Athena-ui-AI.git
cd Athena-ui-AI
python3 Athena.v6.py
```

Leave Terminal open. The launcher checks its own page and opens a browser. **On this Mac** indicates that Athena found a local chat model. If the indicator says **Offline**, open Settings, select an installed model and click **Reconnect**. To stop the launcher, press Control+C.

### 3. Try a conversation

Ask “My workshop has a €600 budget. Suggest three ways to divide it.” Then ask “What if I double it?” Expand **Context** under the second answer to see which model, context window and earlier turns were used. The counts describe the input Athena prepared. They cannot establish which details the model understood.

## Better answers

| Setting | What it changes |
| --- | --- |
| **Direct** | The default answers the question first, uses earlier context and handles multi-part requests in order. |
| **Minimal** | Keeps style guidance short. Give the model your preferred format and level of detail. |
| **Strategy** | Adds constructive disagreement and practical next steps when useful. |
| **Reply length** | Brief, Standard, Detailed and Extended request up to 512, 2,048, 3,072 and 4,096 tokens per segment. Context limits can lower this ceiling. |
| **Auto-continue** | On by default. Up to three text segments per reply. Switch it off to enforce one segment. Voice replies use one segment. |
| **Web requests** | Ask first previews normal web requests. Automatic also searches directly when asked in plain language or by voice. Explicit slash commands run directly in regular chats. |
| **Context window** | Choose 8K, 16K (default) or 32K tokens, subject to the model’s declared limit. Try 8K if memory is tight. |
| **Recall** | Starts with **This chat**. Opt into **Include saved chats** to retrieve up to two matching user excerpts from other conversations in the same project. Ungrouped chats can only draw from other ungrouped chats. |
| **File context** | Follow up on the latest attachments, or choose **New files only** to keep older files out of the next answer. |

The full transcript stays available in the sidebar. Each model request uses a smaller selection of recent exchanges, matching older passages and relevant file excerpts. V6 quotes legacy replies as reference material to reduce imitation of an old persona. Retrieval uses keyword overlap and estimated token costs. It can miss information. Mention a distinctive name or repeat a crucial constraint.

If an answer runs long, use **Stop** or Escape. Automatic continuation only runs when Ollama reports a length stop and supplies new answer text. The same search results are reused. If you hit the cap, **Continue** adds to the existing reply, including a cut-off reply reopened from an earlier version. **Try again** replaces the last reply. Branch first to preserve both versions. Generation has a three-minute timeout per run. A normal stop, a service failure or a missing fact needs a different remedy from a length stop.

## Organise your work

- **Projects** groups chats around shared instructions. Choose **New project**, give it a name and a brief, then **Apply** or **New chat here**. Pin a chat in the same panel. With saved-chat recall enabled, mention an exact filename from another conversation in that project to use it.
- **Memory** saves up to 500 characters each for career, ambitions and preferences. Add your preferred name or writing style here. Turn off **Use saved details in replies** and save to pause it. Removing memory leaves existing transcripts intact.
- **Writing desk** opens an editable copy of an answer. Save up to ten recent versions per chat, download Markdown or attach the draft for another pass. Save versions after the first message in a regular chat.
- **Branch** creates an independent copy through a selected reply, including its files. Editing a user message starts a branch with the earlier history and editable text. Reattach files for the changed turn. Branch copies use additional disk space.
- **Temporary chat** skips Athena’s transcript storage, profile, projects, file attachments, saved-chat recall and web tools. Leaving the conversation discards it. Local services, browser features and manual exports may keep separate records.
- Search titles, messages, projects and filenames with **⌘K**. Start a new chat with **⇧⌘O**. Press Enter to send or Shift+Enter for a line break. Use the download icon to export a transcript as text.

## Attachments

Click **+**, drop files or paste a file into Chat. Select a sent file chip to download the original. Each turn accepts up to six files and six visual inputs. The general size limit is 100 MiB per file, with 32 MiB for recognised documents. Pending uploads share a roughly 160 MiB in-memory limit.

| Input | What the model receives |
| --- | --- |
| Text, Markdown, code, JSON, CSV and TSV | Selected passages. Simple CSV/TSV tables also get local numeric summaries for up to 12 columns, assuming a header row. The summary skips irregular or large tables. |
| PDF | Extracted text from up to 300 pages, or limited page previews for some scans on macOS. No general OCR. |
| DOCX, XLSX, PPTX, ODT, ODS and ODP | Extracted text or cell values. Formatting, charts, formulas and embedded objects can be lost. |
| Images | A resized preview when the browser can decode it and the selected local model supports vision. |
| Videos | Four sampled frames. Sound and movement between the frames are omitted. |
| Other binary files | **Storage only** means the original is saved with the message but Athena cannot interpret it. |

## Voice

1. In **Settings**, choose a language, **Find microphones** and allow access. Select **Check speech setup**.
2. Choose a local speaking voice and use **Preview voice**. English (UK) is preferred when installed. Voice availability depends on your Mac and browser.
3. For dictation, click the microphone, speak, click **Done**, review the text and send. With the composer empty, choose **Voice** for a turn-by-turn spoken conversation. You can pause, interrupt and end the call.

The browser may offer an [on-device speech pack](https://developer.mozilla.org/en-US/docs/Web/API/SpeechRecognition/processLocally). If unavailable, a compatible Ollama installation can use [local audio transcription](https://docs.ollama.com/api/audio-transcriptions). In another Terminal tab run `ollama pull gemma4:e2b`, then choose **Automatic · local**. This optional model is a separate download. Athena stores regular voice transcripts and discards microphone audio after transcription.

## Web sources

Chat uses the local model by default. A bare URL does not fetch a page. An explicit web command in a regular chat sends its argument to Ollama’s online service. No result file needs to be attached manually.

| In Athena chat | Behaviour |
| --- | --- |
| `/search latest Paris exhibition dates` | Looks up the topic, attaches up to six snippets and starts the answer. |
| `/read https://ollama.com/` | Requests the text of one public HTTPS page, then asks your model to summarise it. Use a URL without credentials, a query string or a fragment. |
| “Search the web for Paris exhibition dates” | Previews the query by default. Select **Search & answer** or enable **Settings → Web requests → Automatic** for future direct requests. |
| “Do a web search” | Offers a previous question for review when possible. A suggestion drawn from history always waits for you to submit it. |
| Globe button | Edit the query or address, then choose **Search & answer** or **Attach only**. The second option lets you inspect the results and add more material before sending. |

### Connecting web search

1. Try a search with Ollama running. Without an API key the app tries the [experimental search and fetch routes in Ollama 0.40.25](https://github.com/ollama/ollama/blob/v0.40.25/server/routes.go). The signed-in app relays the request to Ollama’s online service. Availability depends on the installed version, account and cloud settings.
2. If prompted to sign in, run `ollama signin` in a separate Terminal tab. Complete sign-in and retry in Athena.
3. You can instead enter a one-use [Ollama API key](https://ollama.com/settings/keys) in the globe dialog, or set `OLLAMA_API_KEY` before launch. The one-use key takes precedence. With a key, Athena contacts [Ollama’s web API](https://docs.ollama.com/capabilities/web-search) directly via HTTPS. The key field clears after submission. Keep keys out of messages, screenshots and Git.

**Privacy.** Automatic mode can send the search terms or URL from a matching typed or spoken request online. Keep private details out of the query. The search payload excludes the rest of the conversation, profile, project instructions, uploaded files and audio. Temporary chat disables web tools. The DuckDuckGo button opens a separate search in your browser and never imports those results automatically.

**Evidence.** A successful lookup stores the returned web text and clickable sources as an attachment to the regular chat. A search snippet can be outdated. A retrieved page may lack important text. Check the original before relying on a claim. If a search fails, the app keeps your draft and displays the error instead of sending a request to the model without evidence.

## Image and video

These tabs use a separate [ComfyUI Desktop](https://www.comfy.org/download) installation. Ordinary chat works without it.

1. Finish ComfyUI setup and leave it running on this Mac.
2. Open **Image** or **Video → Set up → Choose folder and download**. Choose ComfyUI’s existing `models` folder in Finder. The app downloads fixed model files from Hugging Face, checks their size and SHA-256 digest and leaves conflicting existing files unchanged.
3. Restart ComfyUI if necessary, select **Check connection**, describe your scene and choose aspect ratio, quality and output size. Render one job at a time.

| Tab | Engine and approximate model storage | Output |
| --- | --- | --- |
| Image | [Stable Diffusion 1.5](https://huggingface.co/stable-diffusion-v1-5/stable-diffusion-v1-5), 4.27 GB, or a compatible self-contained local SD/SDXL checkpoint | PNG, native or 2× upscale |
| Video | [Wan 2.1 text-to-video 1.3B](https://huggingface.co/Wan-AI/Wan2.1-T2V-1.3B) with encoder and VAE, 9.83 GB | Silent MP4 at 16 fps for 1–5 seconds, native or upscaled to 720p, 1080p or 1440p. Super HD is limited to 1–2 seconds. |

For a 16 GB Mac, start with **Draft → Native → 1 second**. Larger jobs can be slow or exhaust available memory. Landscape video uses 512×288, 640×352 or 768×432 internal frames for Draft, Standard or Fine. HD presets resize these frames. Generation uses text prompts. Chat attachments do not condition the render.

<details>
<summary>Manual model locations relative to ComfyUI’s models folder</summary>

- `checkpoints/v1-5-pruned-emaonly.safetensors`
- `diffusion_models/wan2.1_t2v_1.3B_fp16.safetensors`
- `text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors`
- `vae/wan_2.1_vae.safetensors`

The setup panel includes direct download links. Review the [Wan model files](https://huggingface.co/Comfy-Org/Wan-2.1) and the model authors’ terms.

</details>

## Storage and privacy

Open Finder, press **⇧⌘G**, then paste `~/Library/Application Support/Athena/`.

- `chats.sqlite3` contains regular chats, sent originals, settings, project briefs, writing versions and saved creative outputs.
- `memory.json` contains the profile notes you explicitly saved.
- Stop the launcher before copying or restoring the **whole folder**. A transcript export omits the original file bytes. Deleting a chat removes its associated attachments and drafts from Athena. Independent branches, backups, downloaded files and ComfyUI outputs remain separate.

Athena does **not** encrypt its database or profile. Protect the Mac account and backups. Never commit the data directory, personal documents or API keys. Treat web pages and attachments as untrusted input. Review generated content, downloaded files and external destinations before relying on them.

The launcher listens on `127.0.0.1:18743` or a free loopback port. A fresh key in the launch link authorises the browser tab. Keep the link private. The browser talks to Ollama on port `11434`. The Python server checks ComfyUI on ports `8000` and `8188`. This is a single-user application. Avoid exposing these services through network forwarding.

## Troubleshooting

| Symptom | Action |
| --- | --- |
| The model asks me to supply search snippets | Confirm you are using v6 and try the explicit `/search` command in a regular chat. If there is a sign-in error, follow the web setup above. |
| A reply still ends early | Check **Auto-continue** and **Context**. Choose **Continue** if the last turn was interrupted. Larger contexts require more memory. |
| Safari shows an HTTPS-Only error or a blank page | From the repository directory run `python3 Athena.v6.py --browser chrome`. Or use `--no-browser` and copy the full private link into a supported browser. Keep HTTPS protection on. |
| A tab stops saving after a restart | Reopen the link printed by the current launcher. Only the current session key works. Avoid editing the same chat from multiple windows. |
| Replies sound hostile, repetitive or unrelated | Choose **Direct** and a clean local model. Check Memory and project instructions. Start a new chat to leave earlier dialogue behind. |
| Ollama reports a system-message ordering error | Use the original local model without embedded conversations. V5 sends one leading system message and has a text-only fallback for compatible Qwen templates. |
| File input fails or the model misses an older fact | Check the file chip, switch to a vision model for images, name the file explicitly or attach a shorter excerpt. Check **Context** under the reply. |
| No microphone or voice | Check browser and macOS microphone permissions, install a local voice or speech pack and run **Check speech setup**. |
| A render stalls or fails | Check ComfyUI, available memory, model filenames and the selected output size. Try a short Draft job. |

## Development

The application code, CSS and JavaScript are embedded in one Python file. No build step is required. Run the server tests with Python. Client tests additionally use Node.js 20+ and its built-in test runner.

```sh
python3 -m py_compile Athena.v6.py
python3 -m unittest discover -s tests -v
node --test tests/chat.test.cjs
```

Tests use temporary storage and simulated service responses. They do not download models or certify speech quality, GPU performance, live search accuracy or the accuracy of generated answers. See the [feature and policy comparison](docs/COMPARISON.md) for the scope of this release.

Model weights, runtimes and third-party services are distributed separately under their own terms. This repository does not include a standalone macOS executable.
