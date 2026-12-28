<p align="center"><img src="docs/athena.svg" width="86" alt="Athena logo"></p>
<h1 align="center">Athena v12</h1>
<p align="center">Private AI for Mac and Android · Local intelligence · Connected knowledge</p>

## Latest builds

| Platform | Download / setup | Status |
| --- | --- | --- |
| macOS | [Athena.v12.py](Athena.v12.py) · [Native desktop upgrade](athena12/install-mac.sh) · [Release guide](athena12/README.md) | Tested release candidate |
| Android / Galaxy Z Fold7 | [APK ZIP (GitHub Actions)](https://github.com/akginvictus/Athena-ui-AI/actions/runs/52201739941/artifacts/18012067908) · [Installation and pairing](athena-mobile/README.md) | Debug-signed 0.3 candidate |

[Complete Flutter source](athena-mobile/) · [Mobile UI](athena-mobile/lib/main.dart) · [Mac gateway](athena-mobile/gateway/mobile_gateway.py) · [Verified build](https://github.com/akginvictus/Athena-ui-AI/actions/runs/52201739941)

### Start here

**Mac:** install Python 3.11+ and Ollama with a local model. Run `python3 Athena.v12.py --self-test` then `python3 Athena.v12.py`. For an existing native Athena.app, follow the [upgrade script](athena12/install-mac.sh) after backing up local data.

**Android:** sign in to GitHub if required, download the APK ZIP, extract Athena.Mobile.apk and install it. Follow the [mobile guide](athena-mobile/README.md) to pair over a private VPN. The Mac must be awake for desktop inference; phone-only reminders work independently. Phone-only AI detects installed Ollama and llama.cpp loopback runtimes. See [one-time phone setup](athena-mobile/PHONE-SETUP.md). A separately installed model runtime and weights are required.

### What is included

- General chat and scoped Live Knowledge, local model selection, evidence citations and multi-model Council.
- Flutter interface with responsive Ask / Work / Life navigation, guided QR/clipboard pairing, original Athena branding, selectable Markdown and local reminders.
- Private TLS pairing, device credentials, revocation and client-side pause; no cloud inference API. Remote access needs a private network connection.
- Phone-only Ollama streaming, model detection and selection, llama.cpp support, and canonical Ouroboros branding across launch and UI. No bundled model runtime or weights.

[Staged roadmap and future iOS adapter](athena-mobile/ROADMAP.md). Upgrade the Mac gateway before using scoped Council if still on 0.1; offline runtime remains a separate installation. The Android pilot does not yet have full desktop parity.

### Verification

At [tested commit ed84098](https://github.com/akginvictus/Athena-ui-AI/commit/ed84098f42fad777587fb628e6a8b3f917a42fa4), CI completed successfully: 107 desktop tests run (1 skipped), 11 gateway tests, 50/50 synthetic retrieval checks, Flutter widget and local HTTP protocol tests, and Android APK compilation. Analyzer reported 34 informational style lints. Physical Fold7, actual model inference, macOS hardware and alarm delivery need device validation. The APK artifact is temporary (expires March 28, 2027); the pinned source remains available. No production certification or guaranteed inference time complexity is claimed.

The legacy Mac release and detailed documentation below are retained for existing users. Their download links and commands refer to **1.0.1**, not v12.

---

## Legacy Athena 1.0.1 documentation

Athena puts chat, voice, documents, writing and visual creation in one browser window on your Mac. Open a document, ask follow-up questions, edit the answer and save a draft. When you return, you can reopen the conversation and download the original file.

**The entire app is [Athena.v8.2.py](Athena.v8.2.py).** It includes the interface, a local Python server and SQLite storage. Ollama runs the language model. ComfyUI handles optional image and video generation. You can use local chat without a paid account, a hosted AI API key or any Python packages from pip.

## Mac release 1.0.1

**[Download Athena 1.0.1 for Mac](https://github.com/akginvictus/Athena-ui-AI/raw/refs/heads/main/releases/Athena-1.0.1-Mac.zip)** · Build 8.2 · Unsigned Python launcher

1. Unzip the download. Stop previous launchers with Control+C and close their tabs.
2. Open Ollama, then double-click **Start-Athena.command**. Keep Terminal open.
3. Choose **Settings → Check this Mac**. Test the microphone and preview the voice. Use **Ask first** to review natural-language web searches.

If macOS blocks the command file, keep its security protections on. From the unzipped folder in Downloads, use Terminal.

```sh
python3 "$HOME/Downloads/Athena-1.0.1-Mac/Athena.v8.2.py"
```

The Python filename retains the development build number. This version updates [Athena 1.0](Athena.v8.1.py). Existing local data stays in place. Before upgrading, stop Athena and back up your [data folder](#storage-and-privacy). Earlier answers are unchanged. Start a new conversation to repeat a lookup. Previous builds remain available, including [v8](Athena.v8.py), [v7](Athena.v7.py), [v6](Athena.v6.py) and [v5](Athena.v5.py).

Public ZIP SHA-256 `9835cee4a634d05a4bcf688e9867b07d2e05dbf3549f1fb0441e1c980b5be1b0`

### Release notes

- **Check this Mac** checks the selected local model, chat storage, listening options, speaking voice and ComfyUI models. Choose a microphone test or voice preview separately. Select **Check model quality** to run six local inference tests.
- Calls recover from an empty browser voice list. An approved spoken search returns to the call. A typed draft stays out of the voice request and returns when you hang up.
- A new direct page reader extracts public static text, titles, descriptions and tags after URL review. Hosted search still needs provider access.
- The web router checks the whole message for phrases such as “keep this local” or “don’t go online” before shortening queries. For confidential work choose **Private**. Language detection cannot cover every possible wording.
- Citation checks now check the direction of common founding and acquisition claims. English-only job checks exclude conflicting language requirements and flag uncertain ones.

- Public questions followed by a request for verified links can span multiple lines. Recognised formatting instructions stay out of the web query. Mixed pasted text requires review.
- Named founder searches check for the name, company and founding relationship in the same passage. When a request for verification has no usable page, Athena indicates what is missing. This check is a text heuristic and can miss relevant accounts.
- Automatic English (UK) output prefers a recognised local British female voice. The first upgrade resets previous English speaker preferences. Choose a specific local UK speaker in Settings to override the default. If none is recognised, Athena shows setup instructions.
- This is a local, single-user Mac release. Web services, model downloads, voice packs and content generation require separate setup. It is unsigned. The regression suite checks routing, sample voice lists, local history and simulated services. Actual hardware, microphones, model quality and provider access vary.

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

[Download Athena.v8.2.py](https://github.com/akginvictus/Athena-ui-AI/raw/refs/heads/main/Athena.v8.2.py) into Downloads, then run this command.

```sh
python3 "$HOME/Downloads/Athena.v8.2.py"
```

Alternatively, clone the repository.

```sh
git clone https://github.com/akginvictus/Athena-ui-AI.git
cd Athena-ui-AI
python3 Athena.v8.2.py
```

Leave Terminal open. The launcher checks its own page and opens a browser. **On this Mac** indicates that Athena found a local chat model. If the indicator says **Offline**, open Settings, select an installed model and click **Reconnect**. To stop the launcher, press Control+C.

### 3. Try a conversation

Ask “My workshop has a €600 budget. Suggest three ways to divide it.” Then ask “What if I double it?” Expand **Context** under the second answer to see which model, context window and earlier turns were used. The counts describe the input Athena prepared. They cannot establish which details the model understood.

## Check model quality

Select **Settings → Check model quality → Run checks**. This sends six synthetic tasks directly to your selected local Ollama model using the current style, a short output budget and temperature zero. It checks ordered answers, a corrected number, arithmetic across two excerpts, evidence limits, quantisation and clear consent. It omits personal chats, attachments, project instructions, Memory and online services. Stop the check or close the dialog at any time.

Each result shows the expected markers and the actual visible model reply before Athena’s corrections. The count measures simple text matches. Inspect the wording before comparing two models. These samples do not establish accuracy on your own work. They also do not test PDF extraction, browsing or audio.

## Better answers

| Setting | What it changes |
| --- | --- |
| **Direct** | The default answers the question first, uses earlier context and handles multi-part requests in order. |
| **Minimal** | Keeps style guidance short. Give the model your preferred format and level of detail. |
| **Strategy** | Adds constructive disagreement and practical next steps when useful. |
| **Reply length** | Brief, Standard, Detailed and Extended request up to 512, 2,048, 3,072 and 4,096 tokens per segment. Context limits can lower this ceiling. |
| **Auto-continue** | On by default. Up to three text segments per reply. Switch it off to enforce one segment. Voice and research replies use one segment. Ask a focused follow-up for more detail. |
| **Web requests** | Private, Ask first, Auto or Deep Research. The header and Settings control the same preference. See [Web sources](#web-sources). |
| **Search provider** | Choose the service that receives search terms and page addresses. The globe menu can override it for one request. |
| **Document search** | Automatic uses a supported installed local embedding model when possible. Keywords only disables embeddings. |
| **Context window** | Choose 8K, 16K (default) or 32K tokens, subject to the model’s declared limit. Try 8K if memory is tight. |
| **Recall** | Starts with **This chat**. Opt into **Include saved chats** to retrieve up to two matching user excerpts from other conversations in the same project. Ungrouped chats can only draw from other ungrouped chats. |
| **File context** | Combine recent and named attachments, or choose **New files only** to disable retrieval of older file contents. Earlier chat messages may still quote them. |

The full transcript stays available in the sidebar. Each model request uses a smaller selection of recent exchanges, matching older passages and relevant file excerpts. Athena quotes legacy replies as reference material to reduce imitation of an old persona. Older user corrections are prioritised. Matching can use local embeddings for long current-thread history. Up to two user excerpts from other eligible chats use word matching only. Token counts are estimates and retrieval can miss information. Mention a distinctive name or repeat a crucial constraint.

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

### Local semantic retrieval

For a lightweight setup, keep your current chat model. Optionally install [all-minilm](https://ollama.com/library/all-minilm) in a second Terminal tab and click **Reconnect** in Settings.

```sh
ollama pull all-minilm
```

Athena prefers an installed local all-minilm and can also recognise embeddinggemma. It checks the model’s declared embedding capability, skips remote models and uses Ollama’s [local embedding endpoint](https://docs.ollama.com/api/embed). This is separate from the chat and voice models. There is no automatic model download. If the model is missing, slow or unavailable, document lookup falls back to keyword and related-term matching. You can disable embeddings in **Document search**.

Athena can retain up to 400,000 extracted characters per document. The shared excerpt budget is dynamic and capped at 24,000 characters for the selected group. Small documents release unused space to larger ones. Long documents are split into overlapping passages with page, slide or sheet markers where available. Local embeddings, when enabled, add a similarity score to word matching. The tab caches vectors and passages for up to five documents in memory. Temporary chats do not use this feature.

File selection uses names, the latest upload and comparison or follow-up cues. It can combine up to six files and six visual inputs. If names repeat, use distinct filenames for different versions. For project files in another chat, first enable **Include saved chats**. Ask for the file by name. The search is scoped to eligible chats. The app does not open arbitrary local folders.

## Voice

**Test on your Mac.** Open **Settings → Check this Mac → Test microphone**, speak for two seconds and choose **Preview voice**. The first test measures signal level. Make a short call to check actual transcription, the accent, turn-taking and playback. Reopen the chat to check the transcript.

Automatic UK output looks for a recognised local British female voice. If the browser lacks a suitable voice or playback fails, the Mac launcher can use an installed UK voice through the system speaker. The system speaker may be audible even when a browser tab is muted. Pause, interrupt or hang up to stop playback. If both routes fail, the call pauses with the reply on screen. Resume to continue with captions.

The app prefers an installed UK listening pack. An installed US English listening pack can handle dictation while the speaking voice remains British. When no compatible pack is available, choose **Download Gemma 4 for speech** in Voice setup. This explicitly requests a multi-GB local model download from Ollama. It can be cancelled. Grant microphone permission separately.

1. In **Settings**, choose a language, **Find microphones** and allow access. Select **Check speech setup**.
2. Choose a local speaking voice and use **Preview voice**. For automatic British female output, install Serena or Kate under **System Settings → Accessibility → Read & Speak → System voice**, then reopen Athena. [Apple voice settings](https://support.apple.com/guide/mac-help/spch638/mac). Voice availability depends on your Mac and browser.
3. For dictation, click the microphone, speak, click **Done**, review the text and send. Choose **Voice** for a turn-by-turn spoken conversation. You can pause, interrupt and end the call.

The browser may offer an [on-device speech pack](https://developer.mozilla.org/en-US/docs/Web/API/SpeechRecognition/processLocally). If unavailable, a compatible Ollama installation can use [local audio transcription](https://docs.ollama.com/api/audio-transcriptions). In another Terminal tab run `ollama pull gemma4:e2b`, then choose **Automatic · local**. This optional model is a separate download. Athena stores regular voice transcripts and discards microphone audio after transcription.

## Web sources

Start with **Ask first**. Enter a public name or “Who founded [company name]?” and review the query in the globe dialog. Choose **Search & answer** or **Attach only**. A bare URL alone does not fetch a page. An internet connection and access to a supported web provider are needed for live lookups.

| Header mode | Behaviour |
| --- | --- |
| **Private** | No new chat lookups. You can read a saved copy. Following a link still opens the site in your browser. |
| **Ask first** | Default. Review natural-language searches and job checks. Explicit `/search`, `/web`, `/research` and `/read` commands can run immediately. Sensitive terms may trigger review. |
| **Auto** | Recognised factual, job and time-sensitive requests can go online. A normal search uses up to two queries and three page requests. Job checks can read six pages. |
| **Deep Research** | Recognised general searches can send up to three related queries and request six public pages. Ordinary chat stays local. Page and job requests keep their own limits. |

The choice persists across regular chats. Temporary chat disables web tools. Upgrades reset an earlier automatic preference to Ask first. If you have enabled Auto, explicitly asking to investigate or verify a subject can request the deeper search. Automatic recognition is imperfect. Use a slash command when you want to make the request unambiguous.

| Example | What happens |
| --- | --- |
| `/search Paris exhibition dates` | Finds public sources and attempts to read relevant pages. |
| `/research history of the Eiffel Tower` | Searches variants, prioritises different sites, removes near-duplicate text and asks the local model for a cited summary when page evidence is available. |
| `/read https://ollama.com/` | Requests one public HTTPS page. Omit query parameters, account details and fragments. |
| “Dig deeper” or “verify this” | Uses the recent public search topic in this conversation. The provider does not receive the full conversation. If the topic is unclear, enter it manually. |
| “Find five current Chief of Staff jobs in Paris” | Proposes or runs the specialised job check. |
| “Check whether these jobs are still open” | Rechecks candidate pages from a recent job search. |
| “Find five more, no repeats” | Reuses the recent search and filters out previously matched job URLs in this chat. |

### Direct public pages

Use the globe and select **Direct HTTPS · no key**, or type /fetch followed by a full public HTTPS address. The alias /scrape works too. Review the exact URL before choosing **Read & answer** or **Attach only**. The Mac contacts that website directly, exposing your IP address and the path. Private mode and temporary chats disable this feature. No browser extension, API key or general-purpose shell access is involved.

The reader accepts a single uncompressed HTML or plain text response of at most 1.5 MB. It keeps up to 120,000 extracted characters including available title, description, tags and body text. The model sees selected passages. It checks public DNS addresses, pins the address for the connection and verifies the TLS hostname. It rejects credentials, URL parameters, fragments, redirects, private addresses and media responses. It sends no browser cookies, runs no JavaScript and cannot pass sign-in, age or bot checks. Some sites may return incomplete text. Read only material you are authorised to access. Page text is untrusted.

### Read and reuse evidence

Expand the **web sources** beside your message to inspect the terms sent, provider, timestamp, page links and short excerpts. A page marked **snippet only** could not be read usefully. Excluded pages are listed separately. Select the file chip to download the evidence snapshot. Search results can reflect a provider's cache.

**Saved research** searches Athena 1.0.1 research snapshots by subject, source title, URL and evidence preview. It starts with this chat. With **Recall → Include saved chats**, it also searches other conversations in the same named project. Attach a copy to ask a question without a new lookup. The copy keeps the original date. Sent copies survive deletion of the original conversation. **New files only** limits automatic use of older evidence. Stored research does not update your personal profile.

For supported web searches, Athena numbers the retrieved passages and builds links from the matching records. It checks citation ranges, numbers, some names and wording. When checks fail it may show brief excerpts directly. It compares selected event years across different sites when the text identifies one event and one year. Conflicting years are flagged. An agreement can still reflect the same underlying source. Names, similar spellings, partial pages and dates can be ambiguous. These checks cannot establish identity, independence, truth or the validity of every inference. Inspect the pages before relying on an answer.

### How job checks work

For strict English-only or English-first searches, language conditions are checked separately from the Apply button. Clear conflicts and unconfirmed working languages are left out of the shortlist. The expanded source list gives each reason. Check the original posting for exceptions.

For the **Search jobs and check pages** option, Athena asks the selected provider for up to ten search results. The server filters obvious directories, closed snippets, duplicate links and unsupported addresses. It requests up to six eligible public HTTPS pages via that provider, inspects the text for application language and applies limited role and location matching. Each batch can consume multiple online service requests. The server records when it retrieved a batch and saves the results with the turn.

For straightforward job searches, the app assembles the answer directly from the matching pages. Expand **Web sources** to see original links, exclusion reasons and short evidence excerpts. Requests for an analysis can also pass the selected evidence to the local model. Page checks cannot prove a particular job is still open, an application form works, every requested condition is met or a date is current. They may miss jobs that need JavaScript, a login, a query parameter or an unfamiliar title. The app never submits an application. It can return fewer matches than requested.

### Connecting web search

Open **Settings → Check this Mac → Open provider test**. Choose **Test search** to send the fixed public query “python.org” to the selected service. This does not submit your draft, save a test chat or run automatically. A one-use key is cleared after the check. Enter it again to run a search. A successful response confirms access at that time. It does not confirm any particular web claim.

1. Try a search with Ollama running. Without an API key the app tries the [experimental search and fetch routes in Ollama 0.40.25](https://github.com/ollama/ollama/blob/v0.40.25/server/routes.go). The signed-in app relays the request to Ollama’s online service. Availability depends on the installed version, account and cloud settings.
2. If prompted to sign in, run `ollama signin` in a separate Terminal tab. Complete sign-in and retry in Athena.
3. You can instead enter a one-use [Ollama API key](https://ollama.com/settings/keys) in the globe dialog, or set `OLLAMA_API_KEY` before launch. The one-use key takes precedence. With a key, Athena contacts [Ollama’s web API](https://docs.ollama.com/capabilities/web-search) directly via HTTPS. The key field clears after submission. Keep keys out of messages, screenshots and Git.

### Optional search providers

Select the default under **Settings → Search provider**. For a single search, select a provider in the globe dialog, expand **Provider access** and enter its key there. A one-use key clears after submission. Automatic lookups use credentials available to the launcher. An account connected to another application does not sign Athena in.

| Provider | Credential | Operations |
| --- | --- | --- |
| Ollama | Signed-in relay where available or `OLLAMA_API_KEY` | [Search and fetch](https://docs.ollama.com/capabilities/web-search) |
| Firecrawl | `FIRECRAWL_API_KEY` | [Search](https://docs.firecrawl.dev/api-reference/endpoint/search) and [scrape](https://docs.firecrawl.dev/api-reference/endpoint/scrape) |
| Tavily | `TAVILY_API_KEY` | [Search](https://docs.tavily.com/documentation/api-reference/endpoint/search) and [extract](https://docs.tavily.com/documentation/api-reference/endpoint/extract) |

To supply a Firecrawl key for the current macOS zsh session, run the following in the same Terminal tab, then launch Athena as above. The prompt hides the value. Substitute the Tavily or Ollama variable name to use that service.

```sh
read -rs "FIRECRAWL_API_KEY?Firecrawl key: "
echo
export FIRECRAWL_API_KEY
```

After stopping Athena, run `unset FIRECRAWL_API_KEY` or close the tab. Provider charges and usage limits may apply to each request. Athena uses only the chosen service. If it fails, check sign-in, edit the terms or choose another provider. There is no automatic switch to a different provider. A cancelled operation can leave already submitted requests at that service.

**Privacy.** Auto and Deep Research can send matching typed or transcribed requests, names, spelling variants, previous public queries and result URLs online. Athena does not add a separate chat transcript, profile, project brief, file bytes or microphone audio to those requests. Any private details you place in the query itself may be shared. A sensitive-word check is only a precaution. Use Private or review terms in Ask first when working with confidential material. The separate DuckDuckGo button opens a search in your browser.

**No results.** A failed request keeps the draft for review. Try the full public name, the organisation or an alternate spelling. A source may block automated access or omit the relevant text. Searches reject non-HTTPS destinations and most links with query strings. The app does not open private accounts or circumvent login screens.

**Answer checks.** Athena uses instructions and targeted checks for unsupported web links, stock-image claims, repository actions, incorrect quantisation claims and unsafe assumptions about consent. The reply labels corrections. Recognition is imperfect. Verify claims and use the original evidence for consequential decisions. New web evidence, saved excerpts and page checks are distinguished in the chat.

## Image and video

Direct creation requests in a regular text chat open the corresponding Studio tab for review. Try `/image a mountain at sunrise` or `/video waves at dusk`. No render starts without choosing Generate. Studio can require separate model downloads.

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
| The model asks me to supply search snippets | Confirm you are using Athena 1.0.1 and try the explicit `/search` command in a regular chat. If there is a sign-in error, follow the web setup above. |
| A reply still ends early | Check **Auto-continue** and **Context**. Choose **Continue** if the last turn was interrupted. Larger contexts require more memory. |
| Safari shows an HTTPS-Only error or a blank page | From the repository directory run `python3 Athena.v8.2.py --browser chrome`. Or use `--no-browser` and copy the full private link into a supported browser. Keep HTTPS protection on. |
| A tab stops saving after a restart | Reopen the link printed by the current launcher. Only the current session key works. Avoid editing the same chat from multiple windows. |
| Replies sound hostile, repetitive or unrelated | Choose **Direct** and a clean local model. Check Memory and project instructions. Start a new chat to leave earlier dialogue behind. |
| Ollama reports a system-message ordering error | Use the original local model without embedded conversations. Athena sends one leading system message and has a text-only fallback for compatible Qwen templates. |
| File input fails or the model misses an older fact | Check the file chip, switch to a vision model for images, name the file explicitly or attach a shorter excerpt. Check **Context** under the reply. |
| No microphone or voice | Check browser and macOS microphone permissions, install a local voice or speech pack and run **Check speech setup**. |
| A render stalls or fails | Check ComfyUI, available memory, model filenames and the selected output size. Try a short Draft job. |

## Development

**Performance.** Document selection counts query word overlap in one pass over chunk terms. Large lists use eight stable byte passes on non-negative scores, then one pass in document order. For fixed vector size and bounded chunk length, ranking and selection take O(N) time and O(N) additional space in the number of chunks. Speech sequencing advances a cursor through the reply. Model inference, embeddings, networking, page parsing and GPU rendering have separate costs. These bounds describe specific code paths.

The application code, CSS and JavaScript are embedded in one Python file. No build step is required. A provider interface groups model discovery, capability checks, embeddings, diagnostic completions and chat streaming. Chat uses only the local Ollama adapter. Web requests use a separate authenticated Python route with Ollama, Firecrawl and Tavily adapters. Run the server tests with Python. Client tests additionally use Node.js 20+ and its built-in test runner.

```sh
python3 -m py_compile Athena.v8.2.py
python3 -m unittest discover -s tests -v
node --test tests/chat.test.cjs
```

The test suite covers the embedded client, persistence, search routing, spelling variants, provider request formats, source attribution, conflicting dates, saved research, job evidence, retrieval, model checks and file handling. Tests use temporary storage and simulated service responses. They do not download models or certify speech quality, GPU performance, live search accuracy or the accuracy of generated answers. See the [feature and policy comparison](docs/COMPARISON.md) for the scope of this release.

Model weights, runtimes and third-party services are distributed separately under their own terms. This repository does not include a standalone macOS executable.
