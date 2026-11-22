# Change Log

This file documents all significant changes made to the Ballerina ai.openai package across releases.

## [Un-released]

### Added
- Add the GPT-6.2 and GPT-6.3 models to `OPEN_AI_MODEL_NAMES`: `gpt-6.2-astra`, `gpt-6.2-sol` and `gpt-6.3-astra`. They accept `low`, `medium`, `high` and `xhigh` reasoning effort. They are available on both the Chat Completions and the Responses API, but tool calling and `generate()` with them require the Responses API: they cannot disable reasoning, and OpenAI rejects function tools with reasoning on Chat Completions. Using tools with them on Chat Completions returns an `ai:Error` before the request is sent
- Add `promptCacheKey`, `promptCacheRetention` and `promptCacheTtl` initialization parameters for OpenAI prompt caching (`prompt_cache_key`, `prompt_cache_retention` for models before `gpt-5.6`, and `prompt_cache_options.ttl` for `gpt-5.6` and later), applied to `chat()` and `generate()` on both the Chat Completions and the Responses APIs
- Add `topP`, `serviceTier` and `safetyIdentifier` initialization parameters (`top_p`, `service_tier`, `safety_identifier`), applied to `chat()` and `generate()` on both APIs
- Add the `PromptCacheRetention` (`IN_MEMORY`, `EXTENDED`), `PromptCacheTtl` (`THIRTY_MINUTES`, `TWELVE_HOURS`) and `ServiceTier` (`AUTO`, `DEFAULT`, `FLEX`, `SCALE`, `PRIORITY`) enums
- Validate `topP` (0 to 1), `promptCacheKey` (not empty or blank) and `safetyIdentifier` (1 to 128 characters) at initialization
- [Add support for the OpenAI Responses API, selectable through the `apiType` configuration](https://github.com/wso2/product-ballerina-integrator/issues/2457)
- [Add the current OpenAI model families to `OPEN_AI_MODEL_NAMES`: `gpt-5.6`, `gpt-5.5`, `gpt-5.5-pro`, `gpt-5.4`, `gpt-5.4-mini`, `gpt-5.4-nano`, `gpt-5.4-pro` and `gpt-5.3-codex`. `gpt-5.4-nano` and `gpt-5.3-codex` are deprecated in this release, as OpenAI shuts them down on 2027-04-01](https://github.com/wso2/product-ballerina-integrator/issues/2457)
- [Add a `reasoningEffort` initialization parameter for reasoning-capable models, applied on both the Chat Completions (`reasoning_effort`) and the Responses (`reasoning.effort`) APIs, matching `ai.azure`](https://github.com/wso2/product-ballerina-integrator/issues/2457)
- [Validate `reasoningEffort` against the selected model at initialization, so an unsupported effort fails fast instead of being rejected by OpenAI on the first call](https://github.com/wso2/product-ballerina-integrator/issues/2457)
- [Add the GPT-6 models to `OPEN_AI_MODEL_NAMES`: `gpt-6-astra`, `gpt-6-sol`, `gpt-6-luna`, `gpt-6.1-sol` and `gpt-6.1-terra`](https://github.com/wso2/product-ballerina-integrator/issues/2457)
- [Return an `ai:Error` before the request when tools (including `generate()`) are used on the Chat Completions API with a model that does not allow it there: `gpt-6-astra`, `gpt-6.1-sol` and `gpt-6.1-terra` require the Responses API, and the `gpt-5.6` family (`gpt-5.6`, `gpt-5.6-sol`, `gpt-5.6-terra`, `gpt-5.6-luna`), `gpt-6-sol` and `gpt-6-luna` require `reasoningEffort = NONE`](https://github.com/wso2/product-ballerina-integrator/issues/2457)
- [Return an `ai:Error` at initialization when a Responses-only model (`gpt-5.2-pro`, `gpt-5.3-codex`, `gpt-5.4-pro`, `gpt-5.5-pro`) is used with `apiType = CHAT_COMPLETIONS`, instead of failing with a 404 on the first call](https://github.com/wso2/product-ballerina-integrator/issues/2457)

### Removed
- Remove the models OpenAI shut down on 2026-12-11 from `OPEN_AI_MODEL_NAMES`: `o3`, `o3-pro`, `gpt-5`, `gpt-5-mini`, `gpt-5-nano` and `gpt-5-pro`
  - **Breaking:** Code that references a removed member (e.g. `O3`, `GPT_5`) no longer compiles. Requests to these models fail at OpenAI either way. Switch to the replacement OpenAI recommends: `GPT_6_2_SOL` for `O3`, `GPT_5` and, with the Responses API, `O3_PRO` and `GPT_5_PRO`; `GPT_6_1_TERRA` for `GPT_5_MINI`; and `GPT_6_LUNA` for `GPT_5_NANO`
- [Remove the models OpenAI has already shut down from `OPEN_AI_MODEL_NAMES`: `gpt-4-0125-preview`, `gpt-4-turbo-preview`, `gpt-3.5-turbo-16k`, `gpt-3.5-turbo-1106`, `o1-mini`, `gpt-4o-audio-preview`, `chatgpt-4o-latest`, `computer-use-preview`, `codex-mini-latest`, `gpt-5-codex`, `gpt-5.1-codex`, `gpt-5.1-codex-mini`, `gpt-5.1-codex-max`, `gpt-5.2-codex`, the `gpt-5*-chat-latest` variants, and the models retired on 2026-10-23: `gpt-4o-2024-05-13`, `gpt-4-turbo`, `gpt-4-turbo-2024-04-09`, `gpt-4-1106-preview`, `gpt-4-0613`, `gpt-3.5-turbo`, `gpt-3.5-turbo-0125`, `o1`, `o1-2024-12-17`, `o1-pro`, `o1-pro-2025-03-19`, `o3-mini`, `o4-mini`, `gpt-4.1-nano` and `gpt-4.1-nano-2025-04-14`. Models with a later announced shutdown are kept](https://github.com/wso2/product-ballerina-integrator/issues/2457)
  - **Breaking:** Code that references a removed member (e.g. `GPT_4_TURBO`, `O1`) no longer compiles. OpenAI has shut these models down, so requests to them fail either way. Switch to a current model such as `GPT_5_5` or `GPT_6_2_SOL`.
- [Remove the ReAct prompting fallback for models without native tool calling. `chatgpt-4o-latest` was the only model that used it, and it is removed above](https://github.com/wso2/product-ballerina-integrator/issues/2457)

### Deprecated
- Deprecate the models with an announced OpenAI shutdown. They still work until then:
  - `gpt-4o`, `gpt-4o-2024-11-20`, `gpt-4o-2024-08-06`, `gpt-4o-mini`, `gpt-4o-mini-2024-07-18`, `gpt-4.1`, `gpt-4.1-2025-04-14`, `gpt-4.1-mini` and `gpt-4.1-mini-2025-04-14` shut down on 2027-01-14. Use `GPT_6_LUNA`
  - `gpt-5.1` and `gpt-5.3-codex` shut down on 2027-04-01. Use `GPT_6_2_SOL`
  - `gpt-5.4-nano` shuts down on 2027-04-01. Use `GPT_6_LUNA`
- Deprecate the `MINIMAL` reasoning effort. Only the shut-down `gpt-5`, `gpt-5-mini` and `gpt-5-nano` models accepted it

### Updated
- The `apiKey` parameter of `ModelProvider` and `EmbeddingProvider` now has the type `AuthConfig`, which accepts an `ApiKeyConfig`, a `WorkloadIdentityConfig` or an `http:BearerTokenConfig` as well as a `string`. Existing code that passes a `string` API key still compiles and sends the same request
  - `ApiKeyConfig` sends the optional `organization` and `project` in the `OpenAI-Organization` and `OpenAI-Project` headers
  - `WorkloadIdentityConfig` exchanges an identity token from your identity provider for a short-lived OpenAI access token (Workload Identity Federation), and caches the access token until it is about to expire
  - `http:BearerTokenConfig` sends an access token obtained elsewhere, which is not refreshed
  - Requires `openai.embeddings` 1.1.0 or later, which accepts request headers, so that the `OpenAI-Organization` and `OpenAI-Project` headers are sent with embedding requests
- [Update batchEmbed to Validate Chunks at Element Level](https://github.com/ballerina-platform/ballerina-library/issues/8171)
- [`apiType` now defaults to `CHAT_COMPLETIONS`; the Responses API is opt-in](https://github.com/wso2/product-ballerina-integrator/issues/2457)
- [Passing `stop` with `apiType = RESPONSES` now returns an `ai:Error` instead of being silently dropped, as the Responses API has no stop-sequence parameter](https://github.com/wso2/product-ballerina-integrator/issues/2457)
- [`generate()` now applies `reasoningEffort` on both the Chat Completions and the Responses API, matching `chat()`](https://github.com/wso2/product-ballerina-integrator/issues/2457)

## [1.2.1] - 2025-07-27

### Added
- [Add `batchEmbed` API in `EmbeddingProvider`](https://github.com/ballerina-platform/ballerina-library/issues/8110)
- Bump AI module dependency version to 1.1.0

## [1.0.0] - 2025-07-09

### Added
- Add Implementations for ModelProvider and EmbeddingProvider
