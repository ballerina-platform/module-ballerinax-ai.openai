## Overview

OpenAI provides powerful AI models for natural language processing, image generation, and other advanced tasks.

The OpenAI connector offers APIs for connecting with OpenAI Large Language Models (LLMs), enabling the integration of advanced conversational AI, text generation, and language processing capabilities into applications.

### Key Features

- Connect and interact with OpenAI Large Language Models (LLMs)
- Support for GPT-6, GPT-5, GPT-4.1, GPT-4o, and other advanced models
- Efficient handling of conversational prompts and completions
- Secure communication with API key authentication

## Prerequisites

Before using this module in your Ballerina application, first you must obtain the nessary configuration to engage the LLM.

- Create an [OpenAI account](https://beta.openai.com/signup/).
- Obtain an API key by following [these instructions](https://platform.openai.com/docs/api-reference/authentication).


## Quickstart

To use the `ai.openai` module in your Ballerina application, update the `.bal` file as follows:

### Step 1: Import the module

Import the `ai.openai;` module.

```ballerina
import ballerinax/ai.openai;
```

### Step 2: Intialize the Model Provider

Here's how to initialize the Model Provider:

```ballerina
import ballerina/ai;
import ballerinax/ai.openai;

final ai:ModelProvider openAiModel = check new openai:ModelProvider("openAiApiKey", modelType = openai:GPT_5_5);
```

The first argument, `apiKey`, sets how the connector authenticates with the OpenAI API. It keeps its name so that existing code still compiles, but it accepts any of the following. The same options apply to `openai:EmbeddingProvider`.

- **API key** (`string`): sent in the `Authorization: Bearer` header, as in the example above.

- **API key with an organization or project** (`openai:ApiKeyConfig`): sends `organization` in the `OpenAI-Organization` header and `project` in the `OpenAI-Project` header, so usage is counted for that organization and project. Set them when your user belongs to more than one organization or accesses projects through a legacy user API key.

    ```ballerina
    final ai:ModelProvider openAiModel = check new openai:ModelProvider(
        {apiKey: "openAiApiKey", organization: "org-...", project: "proj_..."}, openai:GPT_5_5);
    ```

- **Workload Identity Federation** (`openai:WorkloadIdentityConfig`): exchanges an identity token from your identity provider (for example, AWS, Google Cloud, Microsoft Entra ID, Kubernetes, or GitHub Actions) for a short-lived OpenAI access token, so no API key is needed. The connector reuses the access token until it is about to expire, then exchanges the identity token again. An access token never outlives the identity token, and a rejected identity token is not exchanged again, so once the identity token expires or is rejected, create a new model provider with a new identity token. See [Workload identity federation](https://developers.openai.com/api/docs/guides/workload-identity-federation) for how to set up the workload identity provider and service account mapping.

    ```ballerina
    final ai:ModelProvider openAiModel = check new openai:ModelProvider({
        identityProviderId: "<workload identity provider ID>",
        serviceAccountId: "<service account ID>",
        identityToken: "<identity token (JWT) from your identity provider>"
    }, openai:GPT_5_5);
    ```

    A module-level `final` provider, as above, cannot be replaced. Use one only when the identity token outlives the application. Many identity tokens expire within an hour, for example Kubernetes projected service account tokens and GitHub Actions OIDC tokens. For those, create the provider where you can replace it, and create a new one with a new identity token before the old identity token expires.

- **Access token** (`http:BearerTokenConfig`): an access token obtained elsewhere, sent in the `Authorization: Bearer` header. The connector does not refresh it, so requests fail once it expires.

> **Note:** Some models are restricted on the default Chat Completions API:
> - `GPT_5_2_PRO`, `GPT_5_3_CODEX`, `GPT_5_4_PRO` and `GPT_5_5_PRO` are available only with `apiType = openai:RESPONSES`.
> - Tool calling and `generate()` with `GPT_6_ASTRA`, `GPT_6_1_SOL`, `GPT_6_1_TERRA`, `GPT_6_2_ASTRA`, `GPT_6_2_SOL` and `GPT_6_3_ASTRA` require `apiType = openai:RESPONSES`.
> - Tool calling and `generate()` with the `GPT_5_6` family, `GPT_6_SOL` and `GPT_6_LUNA` require `reasoningEffort = openai:NONE`, or `apiType = openai:RESPONSES`.

### Step 3 (optional): Configure prompt caching and request settings

These settings apply to every `chat()` and `generate()` call made through the provider, on both the Chat Completions and the Responses API. Settings you leave unset are not sent.

```ballerina
final ai:ModelProvider openAiModel = check new openai:ModelProvider("openAiApiKey", openai:GPT_5_4,
    promptCacheKey = "support-agent-v1",
    promptCacheRetention = openai:EXTENDED,
    serviceTier = openai:FLEX,
    timeout = 300
);
```

| Parameter | Description |
|---|---|
| `promptCacheKey` | A stable key for requests that share a common prompt prefix, which improves prompt-cache hit rates. |
| `promptCacheRetention` | For models before `gpt-5.6`: `IN_MEMORY` or `EXTENDED`, which keeps cached prefixes for up to 24 hours. When not set, OpenAI picks one based on your organization's data retention settings. `gpt-5.5` and `gpt-5.5-pro` accept only `EXTENDED`. |
| `promptCacheTtl` | For `gpt-5.6` and later models: `THIRTY_MINUTES` (the default) or `TWELVE_HOURS`. `TWELVE_HOURS` is supported on the Responses API only. |
| `topP` | Nucleus sampling, between 0 and 1. Adjust either this or `temperature`, not both. |
| `serviceTier` | `AUTO`, `DEFAULT`, `FLEX`, `SCALE` or `PRIORITY`. `FLEX` is cheaper but slower and may be temporarily unavailable, so use a longer `timeout` and a `retryConfig`. |
| `safetyIdentifier` | A stable identifier (at most 128 characters) for your application's end user, used by OpenAI to detect abuse. Hash usernames or email addresses before use. |

> **Prompt caching tips.** See OpenAI's [prompt caching guide](https://platform.openai.com/docs/guides/prompt-caching) for current limits.
> - OpenAI caches prompts of 1024 tokens or more automatically. Caching works on the prompt prefix, so keep static content (system instructions, tool definitions) first and variable content last.
> - Use one `promptCacheKey` per group of requests that share a prefix. OpenAI recommends keeping each key and prefix combination under about 15 requests per minute.
> - These settings belong to the provider instance. To use a different `promptCacheKey` or `safetyIdentifier` per end user, create a provider per user.
> - Not every model supports `EXTENDED` retention or the `FLEX` tier. An unsupported combination is rejected by OpenAI and returned as an `ai:Error`.

### Step 4: Invoke chat completion

```ballerina
ai:ChatMessage[] chatMessages = [{role: "user", content: "hi"}];
ai:ChatAssistantMessage response = check openAiModel->chat(chatMessages, tools = []);

chatMessages.push(response);
```
