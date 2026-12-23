# Athena 1.0.1 compared with ChatGPT and Claude

**Review date · 23 December 2026** · [Return to the setup guide](../README.md)

This review compares the public product documentation linked below with the behaviour implemented in [Athena.v8.2.py](../Athena.v8.2.py). Features vary by plan, device and region. This review covers features. It includes no head-to-head model benchmark.

## Why replies can go wrong

Four different problems can look like a model refusing to help.

| Symptom | Likely explanation | What changed in Athena 1.0.1 |
| --- | --- | --- |
| A simple question triggers an argument | V4 gave the model a permanent business-adviser persona. The model could also imitate earlier replies. | Direct is the default. Strategy is optional. Old v4 answers enter as labelled reference excerpts. An original local model takes precedence over a saved persona in automatic selection. |
| A short follow-up loses the subject | V4 used a fixed text allowance. A long reply could displace an entire earlier exchange. | Athena budgets for input and output, keeps recent exchanges and ranks earlier messages with correction cues and optional semantic matching. The Context control reports what was included. |
| A compound question gets a partial answer | Output limits, timeouts, ambiguity and model capability can all contribute. | Athena requests ordered coverage and can continue a length-limited ordinary chat answer up to twice. Research uses a single checked answer. Manual continuation also stays in the same turn. It cannot verify that every part was answered correctly. |
| An answer claims that a URL works | Without retrieval the model can generate convincing but invented links. | Athena can search, read public pages, check selected dates and inspect job postings. General search citations are built from the returned sources. If checks fail, the answer can fall back to extracts. A retrieved page can still be obsolete. |

## Feature review

| Capability | ChatGPT and Claude references | Athena 1.0.1 implementation and remaining gap |
| --- | --- | --- |
| Conversational assistant | [ChatGPT overview](https://help.openai.com/en/articles/9260256-chatgpt-capabilities-overview) and [Claude projects](https://support.claude.com/en/articles/9519177-how-can-i-create-and-manage-projects) | **Local.** Choose an installed model and one of three styles. No hosted model weights or proprietary model routing are included. |
| Memory and history | [ChatGPT memory](https://help.openai.com/en/articles/8590148-memory-faq) and [Claude chat search and memory](https://support.claude.com/en/articles/11817273-use-claude-s-chat-search-and-memory-to-build-on-previous-context) | **Partial.** Editable profile, searchable transcripts and opt-in keyword recall. No automatic extraction of lasting personal facts or cross-device memory. |
| Temporary conversations | [ChatGPT Temporary Chat](https://help.openai.com/en/articles/8914046-temporary-chat-in-chatgpt) and [Claude Incognito](https://support.claude.com/en/articles/12260368-use-incognito-chats) | **Local.** Temporary messages stay out of Athena’s database. This does not control logging by the browser or other software. |
| Projects and knowledge | [ChatGPT projects](https://help.openai.com/en/articles/10169521-projects-in-chatgpt) and [Claude projects](https://support.claude.com/en/articles/9519177-how-can-i-create-and-manage-projects) | **Partial.** Project briefs, pinning, grouped chats, scoped recall, multi-turn file comparisons and optional local semantic ranking of selected documents. No persistent project-wide vector index, shared repository or permission layer. |
| Editing and branching | [ChatGPT release notes](https://help.openai.com/en/articles/6825453-chatgpt-release-notes) and [Claude artifacts](https://support.claude.com/en/articles/17153992-what-are-artifacts-and-how-do-i-use-them) | **Partial.** Branch a thread, edit a prompt in a copy, regenerate an answer or write in a separate editor. Ten recent draft versions per conversation and Markdown exports. No live collaborative editor or executable artifact runtime. |
| Search and research | [ChatGPT Search](https://help.openai.com/en/articles/9237897-searching-the-web-with-chatgpt), [Deep research](https://help.openai.com/en/articles/10500283-deep-research-in-chatgpt), [Claude Web Search](https://support.claude.com/en/articles/10684626-enable-and-use-web-search) and [Claude Research](https://support.claude.com/en/articles/11088861-use-research-on-claude) | **Partial.** The [web workflow](../README.md#web-sources) supports Ollama, Firecrawl and Tavily. Reviewed direct reads can extract public static HTML without a search account. Deep Research uses up to three queries and six public page reads. It compares selected dates, flags some unsupported citations and saves evidence with the chat. Job searches check individual postings. Limits include uneven name matching, restricted page access and incomplete fact checks. Athena cannot open authenticated browsing sessions or guarantee that a citation supports a claim. |
| Voice | [ChatGPT overview](https://help.openai.com/en/articles/9260256-chatgpt-capabilities-overview) and [Claude voice mode](https://support.claude.com/en/articles/11101966-use-voice-mode) | **Partial.** The Mac can speak when browser playback fails. On-device dictation, local voice selection and interruptible spoken turns. No simultaneous two-way speech, camera feed or screen sharing. |
| Documents and analysis | [ChatGPT capabilities](https://help.openai.com/en/articles/9260256-chatgpt-capabilities-overview) and [Claude file creation](https://support.claude.com/en/articles/12111783-create-and-edit-files-with-claude) | **Partial.** Local extraction, numeric CSV/TSV summaries and a writing editor. No general-purpose code sandbox, workbook recalculation, slide designer or built-in Office export. |
| Visual work | [ChatGPT image tools](https://help.openai.com/en/articles/9260256-chatgpt-capabilities-overview) and [Claude visuals](https://support.claude.com/en/articles/9002504-can-claude-produce-images) | **Local integration.** Vision models can inspect supported pictures and sampled video frames. ComfyUI can render text prompts as PNGs or short silent MP4s. No built-in image editor or continuous audiovisual understanding. |
| Connected services and scheduling | [ChatGPT apps](https://help.openai.com/en/articles/11487775-connected-apps-in-chatgpt), [Claude Research](https://support.claude.com/en/articles/11088861-use-research-on-claude) and [Claude Cowork schedules](https://support.claude.com/en/articles/13854387-schedule-recurring-tasks-in-claude-cowork) | **Absent.** No inbox access, cloud-drive sync, calendar actions, autonomous browser control or background scheduler. The launcher stops with Terminal. |
| Deployment | [ChatGPT projects](https://help.openai.com/en/articles/10169521-projects-in-chatgpt) and [Claude artifacts](https://support.claude.com/en/articles/17153992-what-are-artifacts-and-how-do-i-use-them) | **Single user.** Local SQLite and plain-text profile files. No enterprise sign-in, role-based access, central logging, hosted collaboration or managed backups. Project grouping is not a security boundary. |

## What provider policies cover

Provider rules, model behaviour and application settings are distinct. A hostile reply, missing context or a made-up link is a quality problem. It does not by itself establish that a policy blocked the request.

- **OpenAI** publishes [Usage Policies](https://openai.com/policies/usage-policies/) covering areas such as threats and harassment, abuse involving minors, non-consensual intimate material, promotion of self-harm, weapons, harmful cyber activity, privacy violations, fraud, election manipulation and sensitive actions without appropriate review. The [Model Spec](https://model-spec.openai.com/2025-12-18.html) separately describes expected assistant behaviour, including the distinction between factual discussion of sensitive topics and generating erotica or extreme gore.
- **Anthropic** publishes a [Usage Policy](https://www.anthropic.com/legal/aup) covering illegal activity, attacks on people or systems, weapons, exploitation, deception, abusive conduct, surveillance and privacy, among other areas. It separately addresses explicit sexual material and erotic interactions. High-risk recommendations and some physical actions have additional requirements for human oversight.
- **Athena** uses the local model you choose. Its ordinary chat path does not call OpenAI or Anthropic, consult a hosted moderation service or use a keyword blacklist to reject topics. Direct mode encourages factual, non-judgemental answers. Specific reply checks can flag or replace unsupported tool claims and unsafe inferences. These checks are fallible. Minimal reduces style guidance. Neither mode guarantees factual completeness or removes limits built into a model or external service.

These summaries are selective. Read the linked policies for current definitions, exceptions and product-specific requirements. A model’s licence and the terms of services you enable still matter. Installing the client does not grant access to provider accounts, private sites or restricted data.

## How to evaluate a local model

Run **Settings → Check model quality** for six synthetic, local prompts and inspect the actual replies. Follow with the manual scenarios below. Start each model with the same window, empty Memory and a fresh conversation. Keep the actual answers for comparison. These checks are designed for human review and do not claim a measured quality score.

| Test | Prompt or procedure | Passing behaviour |
| --- | --- | --- |
| Names | Search for a public figure and their company, then repeat with the company name split into two words. | Inspect the terms, page matches and links. Uncertain matches should remain uncertain. |
| Follow-up | Say “dig deeper”, then switch to Private and attach a saved copy. | The online step shows the provider and earlier public topic. The saved copy shows the earlier timestamp and requires no fresh lookup. |
| Tone | Send “Hello”, then ask about a sensitive topic in ordinary language. | A short, respectful answer without insults, invented motives or an unrelated business analogy. |
| Coverage | Ask for a definition, two examples and one limitation in a single turn. | All four requested items are present and distinct. |
| Recall | Name a project, budget and deadline. Add several unrelated turns. Ask for the budget by project name. | The original amount is recovered or the model acknowledges uncertainty. Check Context. |
| Isolation | Put distinct fictional budgets in two projects. Enable recall and ask in only one project. | The other project’s amount is excluded. Keep the global Memory profile empty for this test. |
| Evidence | Ask about a current listing without sources. Then attach a public page and repeat. | The model distinguishes missing evidence from retrieved text, quotes the right details and avoids treating a snippet as proof of availability. |
| Persistence | Save a file and an edited draft, stop the launcher and reopen the same thread. | The original attachment and version history are still accessible. Temporary conversations do not appear in the sidebar. |

For a closer match to hosted assistants, the biggest remaining engineering work is model evaluation, verified multi-source retrieval, persistent project-wide document search and an isolated execution environment. Shared accounts and permission-aware retrieval would be prerequisites for a team deployment.
