// Copyright (c) 2025 WSO2 LLC (http://www.wso2.com).
//
// WSO2 LLC. licenses this file to you under the Apache License,
// Version 2.0 (the "License"); you may not use this file except
// in compliance with the License.
// You may obtain a copy of the License at
//
// http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing,
// software distributed under the License is distributed on an
// "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
// KIND, either express or implied.  See the License for the
// specific language governing permissions and limitations
// under the License.

import ballerina/ai;
import ballerina/http;

# Configurations for controlling the behaviours when communicating with a remote HTTP endpoint.
@display {label: "Connection Configuration"}
public type ConnectionConfig record {|

    # The HTTP version understood by the client
    @display {label: "HTTP Version"}
    http:HttpVersion httpVersion = http:HTTP_2_0;

    # Configurations related to HTTP/1.x protocol
    @display {label: "HTTP1 Settings"}
    http:ClientHttp1Settings http1Settings?;

    # Configurations related to HTTP/2 protocol
    @display {label: "HTTP2 Settings"}
    http:ClientHttp2Settings http2Settings?;

    # The maximum time to wait (in seconds) for a response before closing the connection
    @display {label: "Timeout"}
    decimal timeout = 60;

    # The choice of setting `forwarded`/`x-forwarded` header
    @display {label: "Forwarded"}
    string forwarded = "disable";

    # Configurations associated with request pooling
    @display {label: "Pool Configuration"}
    http:PoolConfiguration poolConfig?;

    # HTTP caching related configurations
    @display {label: "Cache Configuration"}
    http:CacheConfig cache?;

    # Specifies the way of handling compression (`accept-encoding`) header
    @display {label: "Compression"}
    http:Compression compression = http:COMPRESSION_AUTO;

    # Configurations associated with the behaviour of the Circuit Breaker
    @display {label: "Circuit Breaker Configuration"}
    http:CircuitBreakerConfig circuitBreaker?;

    # Configurations associated with retrying
    @display {label: "Retry Configuration"}
    http:RetryConfig retryConfig?;

    # Configurations associated with inbound response size limits
    @display {label: "Response Limit Configuration"}
    http:ResponseLimitConfigs responseLimits?;

    # SSL/TLS-related options
    @display {label: "Secure Socket Configuration"}
    http:ClientSecureSocket secureSocket?;

    # Proxy server related options
    @display {label: "Proxy Configuration"}
    http:ProxyConfig proxy?;

    # Enables the inbound payload validation functionality which provided by the constraint package. Enabled by default
    @display {label: "Payload Validation"}
    boolean validation = true;
|};

# Defines which OpenAI API endpoint to use for model interactions.
@display {label: "OpenAI API Type"}
public enum ApiType {
    # Use the OpenAI Chat Completions API (`/chat/completions`)
    CHAT_COMPLETIONS = "chat_completions",
    # Use the OpenAI Responses API (`/responses`)
    RESPONSES = "responses"
}

# Constrains the effort spent on reasoning for reasoning-capable models.
# Supported by both the Chat Completions API (`reasoning_effort`) and the Responses API (`reasoning.effort`).
# Reducing reasoning effort can result in faster responses and fewer tokens used on reasoning.
#
# Each model accepts only a subset of these values; for example, `gpt-5.1` accepts
# `none`, `low`, `medium` and `high`, while `gpt-5.5-pro` accepts only `medium`, `high` and `xhigh`.
# The value is validated against the selected model when the provider is initialized.
#
# Note: the `max` effort accepted by the `gpt-5.6` and `gpt-6` families cannot be represented yet, because
# `ballerinax/openai.chat` and `ballerinax/openai.responses` declare a closed `ReasoningEffort`
# union without it. Add `MAX` here once those connectors are regenerated.
@display {label: "Reasoning Effort"}
public enum ReasoningEffort {
    NONE = "none",
    # Accepted only by the `gpt-5`, `gpt-5-mini` and `gpt-5-nano` models, which OpenAI shut down on 2026-12-11.
    # # Deprecated
    # No supported model accepts this value. Use `LOW` instead.
    @deprecated
    MINIMAL = "minimal",
    LOW = "low",
    MEDIUM = "medium",
    HIGH = "high",
    XHIGH = "xhigh"
}

# Model types for OpenAI
@display {label: "OpenAI Model Names"}
public enum OPEN_AI_MODEL_NAMES {
    # # Deprecated
    # OpenAI shuts this model down on 2027-01-14. Use `GPT_6_LUNA` instead.
    @deprecated
    GPT_4O = "gpt-4o",
    # # Deprecated
    # OpenAI shuts this model down on 2027-01-14. Use `GPT_6_LUNA` instead.
    @deprecated
    GPT_4O_2024_11_20 = "gpt-4o-2024-11-20",
    # # Deprecated
    # OpenAI shuts this model down on 2027-01-14. Use `GPT_6_LUNA` instead.
    @deprecated
    GPT_4O_2024_08_06 = "gpt-4o-2024-08-06",
    # # Deprecated
    # OpenAI shuts this model down on 2027-01-14. Use `GPT_6_LUNA` instead.
    @deprecated
    GPT_4O_MINI = "gpt-4o-mini",
    # # Deprecated
    # OpenAI shuts this model down on 2027-01-14. Use `GPT_6_LUNA` instead.
    @deprecated
    GPT_4O_MINI_2024_07_18 = "gpt-4o-mini-2024-07-18",
    # # Deprecated
    # OpenAI shuts this model down on 2027-01-14. Use `GPT_6_LUNA` instead.
    @deprecated
    GPT_4_1_2025_04_14 = "gpt-4.1-2025-04-14",
    # # Deprecated
    # OpenAI shuts this model down on 2027-01-14. Use `GPT_6_LUNA` instead.
    @deprecated
    GPT_4_1 = "gpt-4.1",
    # # Deprecated
    # OpenAI shuts this model down on 2027-01-14. Use `GPT_6_LUNA` instead.
    @deprecated
    GPT_4_1_MINI_2025_04_14 = "gpt-4.1-mini-2025-04-14",
    # # Deprecated
    # OpenAI shuts this model down on 2027-01-14. Use `GPT_6_LUNA` instead.
    @deprecated
    GPT_4_1_MINI = "gpt-4.1-mini",
    # # Deprecated
    # OpenAI shuts this model down on 2027-04-01. Use `GPT_6_2_SOL` instead.
    @deprecated
    GPT_5_1 = "gpt-5.1",
    GPT_5_2 = "gpt-5.2",
    GPT_5_2_PRO = "gpt-5.2-pro",
    # # Deprecated
    # OpenAI shuts this model down on 2027-04-01. Use `GPT_6_2_SOL` instead.
    @deprecated
    GPT_5_3_CODEX = "gpt-5.3-codex",
    GPT_5_4 = "gpt-5.4",
    GPT_5_4_MINI = "gpt-5.4-mini",
    # # Deprecated
    # OpenAI shuts this model down on 2027-04-01. Use `GPT_6_LUNA` instead.
    @deprecated
    GPT_5_4_NANO = "gpt-5.4-nano",
    GPT_5_4_PRO = "gpt-5.4-pro",
    GPT_5_5 = "gpt-5.5",
    GPT_5_5_PRO = "gpt-5.5-pro",
    # Alias that always routes to the latest `gpt-5.6-sol` snapshot.
    GPT_5_6 = "gpt-5.6",
    GPT_5_6_SOL = "gpt-5.6-sol",
    GPT_5_6_TERRA = "gpt-5.6-terra",
    GPT_5_6_LUNA = "gpt-5.6-luna",
    GPT_6_ASTRA = "gpt-6-astra",
    GPT_6_SOL = "gpt-6-sol",
    GPT_6_LUNA = "gpt-6-luna",
    GPT_6_1_SOL = "gpt-6.1-sol",
    GPT_6_1_TERRA = "gpt-6.1-terra",
    GPT_6_2_ASTRA = "gpt-6.2-astra",
    GPT_6_2_SOL = "gpt-6.2-sol",
    GPT_6_3_ASTRA = "gpt-6.3-astra"
}

@display {label: "OpenAI Embedding Model Names"}
public enum OPEN_AI_EMBEDDING_MODEL_NAMES {
    TEXT_EMBEDDING_3_SMALL = "text-embedding-3-small",
    TEXT_EMBEDDING_3_LARGE = "text-embedding-3-large",
    TEXT_EMBEDDING_ADA_002 = "text-embedding-ada-002"
}
// ── Chat Completions streaming types ───────────────────────────────────────
// Models the streamed `chat.completion.chunk` objects emitted by the
// /chat/completions endpoint when `stream` is true.
// Reference: https://platform.openai.com/docs/api-reference/chat-streaming/streaming

# A streamed chunk of a chat completion response, as part of a Server-Sent Events
# stream from the /chat/completions endpoint (object "chat.completion.chunk").
#
# Only `choices` is required. OpenAI itself sends the metadata fields on every chunk, but
# OpenAI-compatible gateways routinely omit some of them, and a chunk that fails to bind is
# now reported as an error rather than skipped - so anything the mapping does not actually
# need is optional, and a bind failure means a genuinely unexpected shape.
type CreateChatCompletionStreamResponse record {
    # Unique identifier for the chat completion; the same across every chunk
    string id?;
    # Object type, always "chat.completion.chunk"
    string 'object?;
    # Unix timestamp (seconds) of creation; the same across every chunk
    int created?;
    # The model used to generate the completion
    string model?;
    # A list of chat completion choices; can hold more than one when `n` > 1,
    # or be empty for the final usage-only chunk
    ChatCompletionStreamChoice[] choices;
    # Fingerprint of the backend configuration the model runs with. Optional, and
    # explicitly `null` (rather than omitted) on some models' streamed chunks (e.g. gpt-5).
    string? system_fingerprint = ();
    # The service tier used for processing the request
    string? service_tier = ();
    # Moderation results for the request input and generated output. Present on
    # the moderation chunk when moderated completions are requested
    ChatCompletionStreamModeration moderation?;
    # Token usage statistics. Null on every chunk except the final one, and only
    # present when `stream_options: { include_usage: true }` was set
    CompletionUsage? usage = ();
};

# Moderation results carried on a streamed moderation chunk, covering both the
# request input and the generated output
type ChatCompletionStreamModeration record {
    # Moderation for the request input; either successful results or an error
    ModerationResults|ModerationError input?;
    # Moderation for the generated output; either successful results or an error
    ModerationResults|ModerationError output?;
};

# Successful moderation results for the request input or generated output
type ModerationResults record {
    # The model used to generate the moderation results
    string model;
    # The moderation results payload
    json results;
    # The type of the object, always "moderation"
    string 'type;
};

# An error produced while attempting moderation
type ModerationError record {
    # Machine-readable error code
    string code;
    # Human-readable error message
    string message;
    # The type of the object, always "error"
    string 'type;
};

# A single choice within a streamed chat completion chunk
type ChatCompletionStreamChoice record {
    # Index of the choice in the list of choices
    int index;
    # The incremental delta of the chat message for this chunk. Defaults to empty: some compatible
    # servers send choices without one (for example, content-filter annotations).
    ChatCompletionStreamResponseDelta delta = {};
    # Log-probability information for the choice, null when not requested
    ChatCompletionStreamChoiceLogprobs? logprobs = ();
    # Reason the model stopped generating tokens; null until the final chunk. A string rather than
    # `FinishReason`, so a reason OpenAI adds later doesn't fail the chunk.
    string? finish_reason = ();
};

# The reason the model stopped generating tokens.
# - `stop`: hit a natural stop point or a provided stop sequence
# - `length`: reached the maximum number of tokens specified in the request
# - `content_filter`: content was omitted due to a content-filter flag
# - `tool_calls`: the model called a tool
# - `function_call`: (deprecated) the model called a function
enum FinishReason {
    STOP = "stop",
    LENGTH = "length",
    TOOL_CALLS = "tool_calls",
    CONTENT_FILTER = "content_filter",
    FUNCTION_CALL = "function_call"
}

# A chat completion delta generated by streamed model responses
type ChatCompletionStreamResponseDelta record {
    # Role of the author of this message; only sent on the first delta. Nullable, as some
    # OpenAI-compatible servers send `null` for the fields a delta doesn't carry.
    string? role = ();
    # The contents of the chunk message, null for non-content deltas
    string? content = ();
    # Reasoning/chain-of-thought fragment. Not emitted by standard OpenAI chat
    # completions; sent by some OpenAI-compatible providers (e.g. DeepSeek uses
    # `reasoning_content`). Mapped to `delta.reasoning` when present.
    string? reasoning_content = ();
    # Alternative field name some providers use for the reasoning fragment
    string? reasoning = ();
    # The refusal message generated by the model, null when not refusing
    string? refusal = ();
    # Incremental tool calls generated by the model
    ChatCompletionMessageToolCallChunk[]? tool_calls = ();
    # Deprecated and replaced by `tool_calls`; the name and arguments of the
    # function to call
    record {
        # The name of the function to call
        string? name = ();
        # The arguments to call the function with, as a JSON string
        string? arguments = ();
    }? function_call = ();
};

# An incremental tool call delivered within a streamed delta. With parallel tool
# calling enabled, several tool calls stream concurrently, distinguished by `index`.
type ChatCompletionMessageToolCallChunk record {
    # Index of the tool call in the message's `tool_calls` array; used to
    # correlate fragments of the same tool call across chunks. Some compatible servers
    # leave it out, in which case the position in the delta's `tool_calls` is used.
    int? index = ();
    # Identifier of the tool call; only sent on the first chunk of the call
    string? id = ();
    # The type of the tool, always "function"; only sent on the first chunk
    string? 'type = ();
    # The function the model is calling
    ChatCompletionMessageToolCallChunkFunction? 'function = ();
};

# The function fragment of a streamed tool call chunk
type ChatCompletionMessageToolCallChunkFunction record {
    # Name of the function to call; only sent on the first chunk of the call
    string? name = ();
    # Incremental fragment of the function arguments, accumulated as a JSON string
    string? arguments = ();
};

# Log-probability information for a streamed choice
type ChatCompletionStreamChoiceLogprobs record {
    # Log probabilities of the content tokens, null when none
    ChatCompletionTokenLogprob[]? content = ();
    # Log probabilities of the refusal tokens, null when none
    ChatCompletionTokenLogprob[]? refusal = ();
};

# Log-probability information for a single token
type ChatCompletionTokenLogprob record {
    # The token
    string token;
    # The log probability of this token
    decimal logprob;
    # UTF-8 byte representation of the token, null when unavailable
    int[]? bytes = ();
    # The most likely tokens and their log probabilities at this position
    ChatCompletionTokenTopLogprob[] top_logprobs;
};

# A candidate token and its log probability at a given position
type ChatCompletionTokenTopLogprob record {
    # The token
    string token;
    # The log probability of this token
    decimal logprob;
    # UTF-8 byte representation of the token, null when unavailable
    int[]? bytes = ();
};

# Usage statistics for the completion request, sent on the final chunk when
# `stream_options: { include_usage: true }` is set
type CompletionUsage record {
    # Number of tokens in the prompt
    int prompt_tokens;
    # Number of tokens in the generated completion
    int completion_tokens;
    # Total tokens used (prompt + completion)
    int total_tokens;
    # Breakdown of tokens used in the completion
    CompletionTokensDetails? completion_tokens_details = ();
    # Breakdown of tokens used in the prompt
    PromptTokensDetails? prompt_tokens_details = ();
};

# Breakdown of tokens used in a completion
type CompletionTokensDetails record {
    # Tokens generated for reasoning (o-series models)
    int reasoning_tokens?;
    # Audio input tokens generated by the model
    int audio_tokens?;
    # Tokens generated by accepted prediction outputs
    int accepted_prediction_tokens?;
    # Tokens generated by rejected prediction outputs
    int rejected_prediction_tokens?;
};

# Breakdown of tokens present in the prompt
type PromptTokensDetails record {
    # Audio input tokens present in the prompt
    int audio_tokens?;
    # Prompt tokens served from cache
    int cached_tokens?;
};

// ── Wire → normalized mapping ──────────────────────────────────────────────
// Projects an OpenAI `chat.completion.chunk` (the wire types above) onto the
// normalized `ai:ChatMessageChunk` that `chatAsStream` must return. Only the
// subset the `ai` type can hold is mapped; everything else is ignored.

# Maps an OpenAI wire chunk onto the normalized `ai:ChatMessageChunk`.
# Forwards tool calls on every chunk (not just the first), so argument fragments
# stream through correctly. `role` is set on every returned chunk, as required
# by `ai:ChatMessageChunk`.
#
# + w - The parsed OpenAI wire chunk
# + return - The normalized chunk consumed by the `ai` module, or `()` when the
# chunk carries nothing for the caller (no choices, or a role-only opening delta)
isolated function toAiChunk(CreateChatCompletionStreamResponse w) returns ai:ChatMessageChunk? {
    if w.choices.length() == 0 {
        return ();
    }
    ChatCompletionStreamChoice choice = w.choices[0];
    ChatCompletionStreamResponseDelta delta = choice.delta;

    string? content = nonEmpty(delta.content);
    // An empty fragment carries no reasoning, so it is not sent on as one.
    string? reasoningFragment = nonEmpty(delta.reasoning_content) ?: nonEmpty(delta.reasoning);

    ai:ToolCallChunk[]? toolCalls = ();
    ChatCompletionMessageToolCallChunk[]? wireToolCalls = delta.tool_calls;
    if wireToolCalls is ChatCompletionMessageToolCallChunk[] {
        ai:ToolCallChunk[] calls = [];
        foreach int position in 0 ..< wireToolCalls.length() {
            ChatCompletionMessageToolCallChunk t = wireToolCalls[position];
            ai:ToolCallChunk toolCall = {index: t.index ?: position};
            string? id = t.id;
            if id is string {
                toolCall.id = id;
            }
            ChatCompletionMessageToolCallChunkFunction? fn = t.'function;
            if fn is ChatCompletionMessageToolCallChunkFunction {
                string? name = fn.name;
                if name is string {
                    toolCall.name = name;
                }
                string? arguments = fn.arguments;
                if arguments is string {
                    toolCall.arguments = arguments;
                }
            }
            calls.push(toolCall);
        }
        toolCalls = calls;
    }

    ai:FinishReason? finishReason = mapFinishReason(choice.finish_reason);
    if content is () && reasoningFragment is () && toolCalls is () && finishReason is () {
        return ();
    }

    ai:ChatMessageChunk chunk = {role: ai:ASSISTANT, content, reasoning: reasoningFragment, toolCalls, finishReason};
    string? id = w?.id;
    if id is string {
        chunk.id = id;
    }
    return chunk;
}

# Returns `value` unless it is empty.
#
# + value - A fragment, if any
# + return - The fragment, or `()` when it is absent or empty
isolated function nonEmpty(string? value) returns string? => value is string && value.length() > 0 ? value : ();

# Safely maps an OpenAI finish reason onto the `ai:FinishReason` enum. The `ai`
# enum has no `function_call` member, so the deprecated `function_call` value is
# folded into `tool_calls`. Any other reason maps to `other`, so the final chunk
# still reaches the caller. Returns `()` when absent.
#
# + finishReason - The finish reason from the wire chunk
# + return - The mapped `ai:FinishReason`, or `()` when absent
isolated function mapFinishReason(string? finishReason) returns ai:FinishReason? {
    match finishReason {
        () => {
            return ();
        }
        STOP => {
            return ai:STOP;
        }
        LENGTH => {
            return ai:LENGTH;
        }
        TOOL_CALLS|FUNCTION_CALL => {
            return ai:TOOL_CALLS;
        }
        CONTENT_FILTER => {
            return ai:CONTENT_FILTER;
        }
    }
    return ai:OTHER;
}

// ── Responses API streaming event wire types ───────────────────────────────
// A trimmed model of the Server-Sent Events emitted by the /responses endpoint
// when `stream` is true. Open records, so unmodeled fields are ignored. Only the
// subset needed to build `ai:ChatMessageChunk` is captured. `ResponsesChunkIterator`
// maps these onto the normalized chunk.
// Reference: https://platform.openai.com/docs/api-reference/responses-streaming

# A single streamed event from the Responses API, discriminated by `type`.
type ResponsesStreamEvent record {
    # Event type (e.g., "response.output_text.delta", "response.output_item.added",
    # "response.function_call_arguments.delta", "response.completed", "error")
    string 'type;
    # Index of the output item this event refers to; used to correlate tool-call fragments
    int? output_index = ();
    # Index of the reasoning summary part this event refers to
    int? summary_index = ();
    # Incremental text/argument fragment (output_text.delta / function_call_arguments.delta)
    string? delta = ();
    # Error message (error event)
    string? message = ();
    # The output item, on "response.output_item.added"/".done"
    ResponsesEventItem? item = ();
    # The full response snapshot, on lifecycle events like "response.completed"
    ResponsesEventResponse? response = ();
};

# The output item carried by a Responses output-item event.
type ResponsesEventItem record {
    # Item type ("message", "function_call", "reasoning", ...)
    string? 'type = ();
    # Identifier of the output item
    string? id = ();
    # Identifier used to correlate the tool result (function_call items)
    string? call_id = ();
    # Name of the function being called (function_call items)
    string? name = ();
};

# The response snapshot carried by a Responses lifecycle event.
type ResponsesEventResponse record {
    # Identifier of the response
    string? id = ();
    # Lifecycle status ("completed", "incomplete", "failed", ...)
    string? status = ();
    # Billing/rate-limit usage, present on the terminal event
    ResponsesEventUsage? usage = ();
    # Failure detail, present on "response.failed"
    ResponsesEventError? 'error = ();
    # Why the response stopped short, present on "response.incomplete"
    ResponsesEventIncompleteDetails? incomplete_details = ();
};

# The failure detail carried by a "response.failed" event.
type ResponsesEventError record {
    # Machine-readable failure code
    string? code = ();
    # Human-readable failure message
    string? message = ();
};

# The reason a response stopped short, carried by a "response.incomplete" event.
type ResponsesEventIncompleteDetails record {
    # Why the response is incomplete ("max_output_tokens", "content_filter", ...)
    string? reason = ();
};

# Token usage carried by the terminal Responses lifecycle event.
type ResponsesEventUsage record {
    # Number of input (prompt) tokens
    int? input_tokens = ();
    # Number of output (completion) tokens
    int? output_tokens = ();
    # Total tokens used
    int? total_tokens = ();
};

# Mutable state carried across one Responses stream while its events are mapped onto chunks.
type ResponsesStreamState record {|
    # Dense, 0-based tool-call index for each Responses `output_index` that started a
    # function call
    map<int> toolCallIndices = {};
    # Number of tool calls started so far; also the next dense index to hand out
    int toolCallCount = 0;
    # Identifier of the response, from `response.created`; set on every chunk, as on the Chat Completions path
    string? responseId = ();
|};

# Maps a single Responses API stream event onto an `ai:ChatMessageChunk`, or
# `()` for lifecycle/other events that carry no answer content. Text deltas,
# tool-call starts (`output_item.added`) and argument fragments
# (`function_call_arguments.delta`) each map to one chunk, with `role` set on
# every one, as required by `ai:ChatMessageChunk`.
#
# + ev - The parsed Responses stream event
# + state - Per-stream state, updated in place as tool calls are seen
# + return - The normalized chunk, or `()` to skip the event
isolated function responsesEventToChunk(ResponsesStreamEvent ev, ResponsesStreamState state)
        returns ai:ChatMessageChunk? {
    if ev.'type == "response.created" {
        ResponsesEventResponse? response = ev.response;
        state.responseId = response is ResponsesEventResponse ? response.id : ();
        return ();
    }
    ai:ChatMessageChunk? chunk = mapResponsesEvent(ev, state);
    string? responseId = state.responseId;
    if chunk is ai:ChatMessageChunk && responseId is string {
        chunk.id = responseId;
    }
    return chunk;
}

// Maps a Responses stream event onto a chunk without its response id; see `responsesEventToChunk`.
isolated function mapResponsesEvent(ResponsesStreamEvent ev, ResponsesStreamState state)
        returns ai:ChatMessageChunk? {
    match ev.'type {
        "response.output_text.delta" => {
            string? delta = ev.delta;
            if delta is string && delta.length() > 0 {
                return {role: ai:ASSISTANT, content: delta};
            }
        }
        "response.reasoning_text.delta"|"response.reasoning_summary_text.delta" => {
            string? delta = ev.delta;
            if delta is string && delta.length() > 0 {
                return {role: ai:ASSISTANT, reasoning: delta};
            }
        }
        "response.reasoning_summary_part.added" => {
            // Each summary part is a paragraph of its own, so later ones are set apart from the one before.
            int? summaryIndex = ev.summary_index;
            if summaryIndex is int && summaryIndex > 0 {
                return {role: ai:ASSISTANT, reasoning: "\n\n"};
            }
        }
        "response.output_item.added" => {
            ResponsesEventItem? item = ev.item;
            if item is ResponsesEventItem && item.'type == "function_call" {
                ai:ToolCallChunk toolCall = {index: nextToolCallIndex(ev.output_index, state)};
                string? callId = item.call_id;
                if callId is string {
                    toolCall.id = callId;
                }
                string? name = item.name;
                if name is string {
                    toolCall.name = name;
                }
                return {role: ai:ASSISTANT, toolCalls: [toolCall]};
            }
        }
        "response.function_call_arguments.delta" => {
            string? delta = ev.delta;
            if delta is string {
                ai:ToolCallChunk toolCall = {
                    index: nextToolCallIndex(ev.output_index, state),
                    arguments: delta
                };
                return {role: ai:ASSISTANT, toolCalls: [toolCall]};
            }
        }
        "response.completed"|"response.incomplete" => {
            return responsesFinalChunk(ev, state);
        }
    }
    return ();
}

# Resolves the Responses `output_index` of a function call onto the dense, 0-based
# tool-call index that `ai:ToolCallChunk.index` is defined to carry.
#
# The Responses API numbers *output items*, so reasoning and message items consume
# indices too and the first tool call of a reasoning model can arrive as index 3.
# `ai:ToolCallChunk.index` is the index used to accumulate fragments of the same call,
# and the Chat Completions path produces a dense 0-based one - a consumer keying an
# array by it must see the same numbering on both APIs. Fragments of one call share an
# `output_index`, so the first sighting allocates and the rest look up.
#
# + outputIndex - The `output_index` from the event, if any
# + state - Per-stream state, updated in place when a new index is allocated
# + return - The dense tool-call index
isolated function nextToolCallIndex(int? outputIndex, ResponsesStreamState state) returns int {
    string key = (outputIndex ?: 0).toString();
    int? existing = state.toolCallIndices[key];
    if existing is int {
        return existing;
    }
    int allocated = state.toolCallCount;
    state.toolCallIndices[key] = allocated;
    state.toolCallCount = allocated + 1;
    return allocated;
}

# Builds the terminal `ai:ChatMessageChunk` for a Responses lifecycle event, carrying
# the finish reason. Token usage is read directly off the raw event by the iterator,
# since `ai:ChatMessageChunk` has no field to carry it.
#
# The Responses API has no `tool_calls` finish reason of its own, so a completed
# response that streamed at least one tool call is reported as `tool_calls` - matching
# what the Chat Completions path emits, so one consumer can drive both APIs.
#
# + ev - The terminal Responses stream event
# + state - Per-stream state, read to decide between `stop` and `tool_calls`
# + return - The final normalized chunk
isolated function responsesFinalChunk(ResponsesStreamEvent ev, ResponsesStreamState state)
        returns ai:ChatMessageChunk {
    ai:FinishReason finishReason = state.toolCallCount > 0 ? ai:TOOL_CALLS : ai:STOP;
    if ev.'type == "response.incomplete" {
        finishReason = responsesIncompleteReason(ev);
    }
    return {role: ai:ASSISTANT, finishReason};
}

# Maps the `incomplete_details.reason` of a "response.incomplete" event onto the
# normalized finish reason; an incomplete response is a truncation, so anything other
# than an explicit content-filter stop is reported as `length`.
#
# + ev - The "response.incomplete" event
# + return - The normalized finish reason
isolated function responsesIncompleteReason(ResponsesStreamEvent ev) returns ai:FinishReason {
    ResponsesEventResponse? response = ev.response;
    if response is ResponsesEventResponse {
        ResponsesEventIncompleteDetails? details = response.incomplete_details;
        if details is ResponsesEventIncompleteDetails && details.reason == "content_filter" {
            return ai:CONTENT_FILTER;
        }
    }
    return ai:LENGTH;
}

# Builds the message for a "response.failed" event, preferring the failure detail the
# Responses API carries on the response snapshot.
#
# + ev - The "response.failed" event
# + return - The failure message
isolated function responsesFailureMessage(ResponsesStreamEvent ev) returns string {
    ResponsesEventResponse? response = ev.response;
    if response is ResponsesEventResponse {
        ResponsesEventError? failure = response.'error;
        if failure is ResponsesEventError {
            string? message = failure.message;
            string? code = failure.code;
            if message is string && code is string {
                return string `Response generation failed (${code}): ${message}`;
            }
            if message is string {
                return string `Response generation failed: ${message}`;
            }
        }
    }
    return "Response generation failed";
}

# Extracts the message from an OpenAI `{"error": {...}}` frame, which either API can emit
# mid-stream when generation is cut short (a rate limit tripped part-way, for example).
#
# + payload - The parsed `data:` payload of one SSE frame
# + return - The error message, or `()` when the payload is not an error frame
isolated function extractStreamErrorFrame(json payload) returns string? {
    if payload !is map<json> {
        return ();
    }
    json? failure = payload["error"];
    if failure is () {
        return ();
    }
    if failure is map<json> {
        json? message = failure["message"];
        if message is string {
            return message;
        }
    }
    return failure.toJsonString();
}

