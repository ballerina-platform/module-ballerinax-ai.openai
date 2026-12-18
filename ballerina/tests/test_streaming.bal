// Copyright (c) 2026 WSO2 LLC (http://www.wso2.com).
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
import ballerina/test;

const STREAM_SERVICE_URL = "http://localhost:8081/sse";

isolated function chatStreamProvider(string scenario) returns ModelProvider|ai:Error =>
    new (API_KEY, GPT_4_1, string `${STREAM_SERVICE_URL}/${scenario}`, apiType = CHAT_COMPLETIONS);

isolated function responsesStreamProvider(string scenario) returns ModelProvider|ai:Error =>
    new (API_KEY, GPT_4O, string `${STREAM_SERVICE_URL}/${scenario}`, apiType = RESPONSES);

// Drains a chunk stream into a list, so a test can assert over the whole sequence.
isolated function collectChunks(stream<ai:ChatMessageChunk, ai:Error?> chunks)
        returns ai:ChatMessageChunk[]|ai:Error {
    ai:ChatMessageChunk[] collected = [];
    while true {
        record {|ai:ChatMessageChunk value;|}|ai:Error? next = chunks.next();
        if next is () {
            return collected;
        }
        if next is ai:Error {
            return next;
        }
        collected.push(next.value);
    }
}

// Concatenates every text fragment in a chunk sequence.
isolated function joinContent(ai:ChatMessageChunk[] chunks) returns string {
    string text = "";
    foreach ai:ChatMessageChunk chunk in chunks {
        string? content = chunk.content;
        if content is string {
            text += content;
        }
    }
    return text;
}

// Concatenates every reasoning fragment in a chunk sequence.
isolated function joinReasoning(ai:ChatMessageChunk[] chunks) returns string {
    string reasoning = "";
    foreach ai:ChatMessageChunk chunk in chunks {
        string? fragment = chunk.reasoning;
        if fragment is string {
            reasoning += fragment;
        }
    }
    return reasoning;
}

// Accumulates streamed tool-call fragments the way a consumer of `ai:ChatMessageChunk` is
// expected to: keyed by `index`, with name and argument fragments joined in arrival order.
isolated function accumulateToolCalls(ai:ChatMessageChunk[] chunks) returns map<[string, string]> {
    map<[string, string]> accumulated = {};
    foreach ai:ChatMessageChunk chunk in chunks {
        ai:ToolCallChunk[]? toolCalls = chunk.toolCalls;
        if toolCalls is () {
            continue;
        }
        foreach ai:ToolCallChunk toolCall in toolCalls {
            string key = toolCall.index.toString();
            [string, string] entry = accumulated[key] ?: ["", ""];
            entry[0] += toolCall?.name ?: "";
            entry[1] += toolCall?.arguments ?: "";
            accumulated[key] = entry;
        }
    }
    return accumulated;
}

// Returns the finish reason of the last chunk that carries one.
isolated function finalFinishReason(ai:ChatMessageChunk[] chunks) returns ai:FinishReason? {
    ai:FinishReason? finishReason = ();
    foreach ai:ChatMessageChunk chunk in chunks {
        ai:FinishReason? reason = chunk.finishReason;
        if reason is ai:FinishReason {
            finishReason = reason;
        }
    }
    return finishReason;
}

// ===== Chat Completions streaming =====

@test:Config
function testChatStreamText() returns ai:Error? {
    ModelProvider model = check chatStreamProvider("text");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[] chunks = check collectChunks(chunkStream);

    test:assertEquals(joinContent(chunks), "Hello world");
    test:assertEquals(finalFinishReason(chunks), ai:STOP);
}

@test:Config
function testChatStreamCarriesResponseMetadataAndRoleOnEveryChunk() returns ai:Error? {
    ModelProvider model = check chatStreamProvider("text");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[] chunks = check collectChunks(chunkStream);

    test:assertTrue(chunks.length() > 0, "Expected at least one chunk");
    test:assertEquals(chunks[0].id, "chatcmpl-1");
    foreach ai:ChatMessageChunk chunk in chunks {
        test:assertEquals(chunk.role, ai:ASSISTANT, "Expected 'role' to be set on every chunk");
    }
}

@test:Config
function testChatStreamToolCalls() returns ai:Error? {
    ModelProvider model = check chatStreamProvider("tools");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Weather and time?"});
    ai:ChatMessageChunk[] chunks = check collectChunks(chunkStream);

    map<[string, string]> toolCalls = accumulateToolCalls(chunks);
    test:assertEquals(toolCalls["0"], ["getWeather", string `{"city":"Colombo"}`]);
    test:assertEquals(toolCalls["1"], ["getTime", "{}"]);
    test:assertEquals(finalFinishReason(chunks), ai:TOOL_CALLS);
}

@test:Config
function testChatStreamReasoningFragments() returns ai:Error? {
    ModelProvider model = check chatStreamProvider("reasoning");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "What is 6 times 7?"});
    ai:ChatMessageChunk[] chunks = check collectChunks(chunkStream);

    test:assertEquals(joinReasoning(chunks), "Let me think");
    test:assertEquals(joinContent(chunks), "42");
}

@test:Config
function testChatStreamSurfacesMidStreamErrorFrame() returns error? {
    ModelProvider model = check chatStreamProvider("midstreamerror");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[]|ai:Error result = collectChunks(chunkStream);

    // A generation cut short must not look like a clean, short answer.
    test:assertTrue(result is ai:Error, "Expected the mid-stream error frame to fail the stream");
    ai:Error err = <ai:Error>result;
    test:assertTrue(err.message().includes("Rate limit reached for gpt-4-turbo"),
            string `Unexpected error message: ${err.message()}`);
}

@test:Config
function testChatStreamSurfacesMalformedFrame() returns error? {
    ModelProvider model = check chatStreamProvider("malformed");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[]|ai:Error result = collectChunks(chunkStream);

    test:assertTrue(result is ai:Error, "Expected a malformed frame to fail the stream");
    test:assertTrue(result is ai:LlmInvalidResponseError,
            "A malformed chunk is an invalid response from the model");
}

// A stream that ends with neither a finish reason nor `[DONE]` was cut short; it must not be
// handed to the caller as a normal completion.
@test:Config
function testChatStreamTruncatedStreamIsAnError() returns error? {
    ModelProvider model = check chatStreamProvider("truncated");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[]|ai:Error result = collectChunks(chunkStream);

    test:assertTrue(result is ai:LlmInvalidResponseError, "A truncated stream must fail, not look complete");
    test:assertTrue((<ai:Error>result).message().includes("ended before the response was complete"),
            string `Unexpected message: ${(<ai:Error>result).message()}`);
}

@test:Config
function testGenerateAsStreamTruncatedStreamIsAnError() returns error? {
    ModelProvider model = check chatStreamProvider("truncated");
    stream<string, ai:Error?> textStream = check model->generateAsStream(`Say hello`);
    string[] fragments = [];
    ai:Error? failure = ();
    while true {
        record {|string value;|}|ai:Error? next = textStream.next();
        if next is () {
            break;
        }
        if next is ai:Error {
            failure = next;
            break;
        }
        fragments.push(next.value);
    }
    test:assertEquals(fragments, ["Partial"], "The text received before the cut-off must still be delivered");
    test:assertTrue(failure is ai:Error, "The truncation must be reported after the partial text");
}

// A finish reason without the `[DONE]` sentinel is a complete response, not a truncated one.
@test:Config
function testChatStreamCompletesWithFinishReasonAndNoDoneSentinel() returns error? {
    ModelProvider model = check chatStreamProvider("nodone");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[] chunks = check collectChunks(chunkStream);

    test:assertEquals(chunks.length(), 2);
    test:assertEquals(chunks[1].finishReason, ai:STOP);
}

// A plain-text frame must be reported with the text the server sent, not with the JSON parser's
// internal error name.
@test:Config
function testChatStreamPlainTextFrameReportsThePayload() returns error? {
    ModelProvider model = check chatStreamProvider("plaintext");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[]|ai:Error result = collectChunks(chunkStream);

    test:assertTrue(result is ai:LlmInvalidResponseError, "A non-JSON frame is an invalid response");
    string message = (<ai:Error>result).message();
    test:assertTrue(message.includes("upstream connect error or disconnect/reset before headers"),
            string `The server's text must be in the message: ${message}`);
    test:assertFalse(message.includes("FromJsonStringError"), string `The parser's error name leaked: ${message}`);
    test:assertTrue((<ai:Error>result).cause() is (),
            "The reason belongs in the message: a query expression surfaces the cause instead of the error");
}

@test:Config
function testChatStreamMalformedFrameMessageShowsThePayload() returns error? {
    ModelProvider model = check chatStreamProvider("malformed");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[]|ai:Error result = collectChunks(chunkStream);

    string message = (<ai:Error>result).message();
    test:assertTrue(message.includes("{not json at all"), string `The payload must be in the message: ${message}`);
    test:assertFalse(message.includes("FromJsonStringError"), string `The parser's error name leaked: ${message}`);
}

@test:Config
function testChatStreamSurfacesHttpErrorStatus() returns error? {
    ModelProvider model = check chatStreamProvider("unauthorized");
    stream<ai:ChatMessageChunk, ai:Error?>|ai:Error result =
        model->chatAsStream({role: ai:USER, content: "Say hello"});

    test:assertTrue(result is ai:Error, "Expected a 401 to fail before the stream opens");
    ai:Error err = <ai:Error>result;
    // The caller needs OpenAI's own message, not just "the stream could not be opened".
    test:assertTrue(err.message().includes("401"), string `Expected the status: ${err.message()}`);
    test:assertTrue(err.message().includes("Incorrect API key provided"),
            string `Expected the API error message: ${err.message()}`);
}

@test:Config
function testGenerateAsStreamProjectsTextFragments() returns error? {
    ModelProvider model = check chatStreamProvider("text");
    stream<string, ai:Error?> fragments = check model->generateAsStream(`Say hello`);
    string text = "";
    check from string fragment in fragments
        do {
            text += fragment;
        };
    test:assertEquals(text, "Hello world");
}

// ===== Responses API streaming =====

@test:Config
function testResponsesChatStreamText() returns ai:Error? {
    ModelProvider model = check responsesStreamProvider("text");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[] chunks = check collectChunks(chunkStream);

    test:assertEquals(joinContent(chunks), "Hello world");
    test:assertEquals(finalFinishReason(chunks), ai:STOP);
}

@test:Config
function testResponsesChatStreamToolCallsUseDenseIndices() returns ai:Error? {
    ModelProvider model = check responsesStreamProvider("tools");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Weather and time?"});
    ai:ChatMessageChunk[] chunks = check collectChunks(chunkStream);

    // The stream opens with a reasoning item, so the tool calls arrive at `output_index` 1 and 2.
    // `ai:ToolCallChunk.index` is a dense tool-call index, as the Chat Completions path produces,
    // so a consumer keying an array by it sees the same numbering on both APIs.
    map<[string, string]> toolCalls = accumulateToolCalls(chunks);
    test:assertEquals(toolCalls.keys().sort(), ["0", "1"]);
    test:assertEquals(toolCalls["0"], ["getWeather", string `{"city":"Colombo"}`]);
    test:assertEquals(toolCalls["1"], ["getTime", "{}"]);
    test:assertEquals(joinReasoning(chunks), "Checking the weather");
}

@test:Config
function testResponsesChatStreamReportsToolCallsFinishReason() returns ai:Error? {
    ModelProvider model = check responsesStreamProvider("tools");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Weather and time?"});
    ai:ChatMessageChunk[] chunks = check collectChunks(chunkStream);

    // The Responses API has no `tool_calls` finish reason of its own, but the normalized stream
    // must report one so a consumer can drive either API.
    test:assertEquals(finalFinishReason(chunks), ai:TOOL_CALLS);
}

@test:Config
function testResponsesChatStreamSurfacesFailedResponse() returns error? {
    ModelProvider model = check responsesStreamProvider("failed");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[]|ai:Error result = collectChunks(chunkStream);

    test:assertTrue(result is ai:Error, "A failed response must not look like a clean completion");
    ai:Error err = <ai:Error>result;
    test:assertTrue(err.message().includes("The model failed to generate a response"),
            string `Unexpected error message: ${err.message()}`);
    test:assertTrue(err.message().includes("server_error"),
            string `Expected the failure code: ${err.message()}`);
}

@test:Config
function testResponsesChatStreamReportsTruncationAsLength() returns ai:Error? {
    ModelProvider model = check responsesStreamProvider("incomplete");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[] chunks = check collectChunks(chunkStream);

    test:assertEquals(joinContent(chunks), "Partial");
    test:assertEquals(finalFinishReason(chunks), ai:LENGTH);
}

@test:Config
function testResponsesChatStreamSurfacesErrorEvent() returns error? {
    ModelProvider model = check responsesStreamProvider("errorevent");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[]|ai:Error result = collectChunks(chunkStream);

    test:assertTrue(result is ai:Error, "Expected the error event to fail the stream");
    ai:Error err = <ai:Error>result;
    test:assertTrue(err.message().includes("Rate limit reached"),
            string `Unexpected error message: ${err.message()}`);
}

@test:Config
function testResponsesChatStreamTruncatedStreamIsAnError() returns error? {
    ModelProvider model = check responsesStreamProvider("truncated");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[]|ai:Error result = collectChunks(chunkStream);

    test:assertTrue(result is ai:LlmInvalidResponseError, "A truncated stream must fail, not look complete");
    test:assertTrue((<ai:Error>result).message().includes("ended before the response was complete"),
            string `Unexpected message: ${(<ai:Error>result).message()}`);
}

@test:Config
function testResponsesChatStreamPlainTextFrameReportsThePayload() returns error? {
    ModelProvider model = check responsesStreamProvider("plaintext");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[]|ai:Error result = collectChunks(chunkStream);

    test:assertTrue(result is ai:LlmInvalidResponseError, "A non-JSON frame is an invalid response");
    string message = (<ai:Error>result).message();
    test:assertTrue(message.includes("upstream connect error or disconnect/reset before headers"),
            string `The server's text must be in the message: ${message}`);
    test:assertFalse(message.includes("FromJsonStringError"), string `The parser's error name leaked: ${message}`);
}

isolated function reasoningResponsesProvider(string scenario) returns ModelProvider|ai:Error =>
    new (API_KEY, GPT_5_5, string `${STREAM_SERVICE_URL}/${scenario}`, apiType = RESPONSES, reasoningEffort = LOW);

// An organization that cannot have reasoning summaries still gets its answer: the request is repeated
// without the summary instead of failing.
@test:Config
function testResponsesChatStreamRetriesWithoutReasoningSummaryWhenRejected() returns error? {
    ModelProvider model = check reasoningResponsesProvider("summaryrejected");
    stream<ai:ChatMessageChunk, ai:Error?> chunkStream = check model->chatAsStream({role: ai:USER, content: "Say hello"});
    ai:ChatMessageChunk[] chunks = check collectChunks(chunkStream);

    string text = "";
    foreach ai:ChatMessageChunk chunk in chunks {
        text += chunk.content ?: "";
    }
    test:assertEquals(text, "Answered");
}

// `generateAsStream` drops the reasoning, so it must not ask for a summary in the first place.
@test:Config
function testResponsesGenerateAsStreamDoesNotRequestAReasoningSummary() returns error? {
    ModelProvider model = check reasoningResponsesProvider("nosummary");
    stream<string, ai:Error?> textStream = check model->generateAsStream(`Say hello`);
    string text = "";
    check from string fragment in textStream
        do {
            text += fragment;
        };
    test:assertEquals(text, "Answered");
}

// Only a rejection about the summary is retried; any other 400 is the caller's to see.
@test:Config
function testResponsesChatStreamDoesNotRetryOtherBadRequests() returns error? {
    ModelProvider model = check reasoningResponsesProvider("badrequest");
    stream<ai:ChatMessageChunk, ai:Error?>|ai:Error result = model->chatAsStream({role: ai:USER, content: "Say hello"});

    test:assertTrue(result is ai:Error, "An unrelated 400 must fail the call");
    test:assertTrue((<ai:Error>result).message().includes("Unsupported parameter"),
            string `Unexpected message: ${(<ai:Error>result).message()}`);
}

@test:Config
function testIsReasoningSummaryRejection() {
    test:assertTrue(isReasoningSummaryRejection(error ai:LlmConnectionError(
            "The model rejected the streaming request with status 400: Your organization must be verified to generate reasoning summaries.")));
    test:assertFalse(isReasoningSummaryRejection(error ai:LlmConnectionError(
            "The model rejected the streaming request with status 400: Unsupported parameter")));
    test:assertFalse(isReasoningSummaryRejection(error ai:LlmConnectionError(
            "The model rejected the streaming request with status 500: summaries unavailable")));
}

@test:Config
function testResponsesChatStreamSurfacesHttpErrorStatus() returns error? {
    ModelProvider model = check responsesStreamProvider("unauthorized");
    stream<ai:ChatMessageChunk, ai:Error?>|ai:Error result =
        model->chatAsStream({role: ai:USER, content: "Say hello"});

    test:assertTrue(result is ai:Error, "Expected a 401 to fail before the stream opens");
    ai:Error err = <ai:Error>result;
    test:assertTrue(err.message().includes("Incorrect API key provided"),
            string `Expected the API error message: ${err.message()}`);
}

@test:Config
function testResponsesChatStreamRejectsStopSequence() returns error? {
    ModelProvider model = check responsesStreamProvider("text");
    stream<ai:ChatMessageChunk, ai:Error?>|ai:Error result =
        model->chatAsStream({role: ai:USER, content: "Say hello"}, stop = "STOP");

    test:assertTrue(result is ai:Error, "The Responses API has no stop-sequence parameter");
    ai:Error err = <ai:Error>result;
    test:assertTrue(err.message().includes("'stop' parameter is not supported"),
            string `Unexpected error message: ${err.message()}`);
}

@test:Config
function testResponsesGenerateAsStreamProjectsTextFragments() returns error? {
    ModelProvider model = check responsesStreamProvider("text");
    stream<string, ai:Error?> fragments = check model->generateAsStream(`Say hello`);
    string text = "";
    check from string fragment in fragments
        do {
            text += fragment;
        };
    test:assertEquals(text, "Hello world");
}
