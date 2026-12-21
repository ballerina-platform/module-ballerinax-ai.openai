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

import ballerina/http;
import ballerina/test;

// Mock Server-Sent Events endpoints backing the streaming tests.
//
// Each scenario gets its own base path so a test can point a provider at exactly the stream
// it wants to exercise: a provider built with `serviceUrl` `.../stream/<scenario>` posts to
// `<scenario>/chat/completions` or `<scenario>/responses` under this service.
service /sse on new http:Listener(8081) {

    // ===== Chat Completions API =====

    // Plain text answer, ending with a finish-reason chunk and a usage-only chunk.
    resource function post text/chat/completions(@http:Payload json payload)
            returns stream<http:SseEvent, error?>|error {
        test:assertEquals(check payload.'stream, true, "Streaming requests must set 'stream'");
        test:assertEquals(check payload.stream_options.include_usage, true,
                "Streaming requests must ask for usage on the final chunk");
        return sseEvents([
            chatChunk(string `{"role":"assistant","content":"Hello"}`),
            // `system_fingerprint` is explicitly null on some models; the chunk must still bind.
            string `{"id":"chatcmpl-1","object":"chat.completion.chunk","created":1,` +
                string `"model":"gpt-4-turbo","system_fingerprint":null,"choices":` +
                string `[{"index":0,"delta":{"content":" world"},"finish_reason":null}]}`,
            chatChunkWithFinishReason("stop"),
            string `{"id":"chatcmpl-1","object":"chat.completion.chunk","created":1,` +
                string `"model":"gpt-4-turbo","choices":[],` +
                string `"usage":{"prompt_tokens":10,"completion_tokens":5,"total_tokens":15}}`,
            "[DONE]"
        ]);
    }

    // An answer cut off at the token limit.
    resource function post cutoff/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":"assistant","content":"Hello"}`),
            chatChunkWithFinishReason("length"),
            "[DONE]"
        ]);
    }

    // A finish reason this connector doesn't know.
    resource function post newreason/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":"assistant","content":"Hello"}`),
            chatChunkWithFinishReason("a_new_reason"),
            "[DONE]"
        ]);
    }

    // The whole answer and its finish reason, then a usage chunk this connector can't read: the answer stands.
    resource function post lateusage/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":"assistant","content":"Hello"}`),
            chatChunkWithFinishReason("stop"),
            string `{"id":"chatcmpl-1","object":"chat.completion.chunk","choices":[],"usage":{"prompt_tokens":"ten"}}`,
            "[DONE]"
        ]);
    }

    // Deltas with `null` for the fields they don't carry, an empty reasoning fragment, a choice without a
    // delta, and a usage chunk with `null` details, as some OpenAI-compatible servers send.
    resource function post nulls/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":null,"content":"Hi","tool_calls":null,"function_call":null,"reasoning_content":""}`),
            string `{"id":"chatcmpl-1","object":"chat.completion.chunk","choices":[{"index":0,"finish_reason":null}]}`,
            chatChunkWithFinishReason("stop"),
            string `{"id":"chatcmpl-1","object":"chat.completion.chunk","choices":[],"usage":{"prompt_tokens":1,` +
                string `"completion_tokens":1,"total_tokens":2,"completion_tokens_details":null,"prompt_tokens_details":null}}`,
            "[DONE]"
        ]);
    }

    // The model refuses.
    resource function post refusal/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":"assistant","refusal":"I can't help "}`),
            chatChunk(string `{"refusal":"with that."}`),
            chatChunkWithFinishReason("stop"),
            "[DONE]"
        ]);
    }

    // Records the request, then answers with text: for checking what `generateAsStream` sends.
    resource function post capture/chat/completions(@http:Payload json payload)
            returns stream<http:SseEvent, error?>|error {
        lock {
            capturedStreamRequest = payload.clone();
        }
        return sseEvents([chatChunk(string `{"role":"assistant","content":"Seen"}`), chatChunkWithFinishReason("stop"), "[DONE]"]);
    }

    // A gateway answers with a large HTML page instead of the API's JSON error.
    resource function post bigerror/chat/completions() returns http:Response {
        http:Response response = new;
        response.statusCode = 502;
        response.setTextPayload("<html>" + string:'join("", ...from int _ in 0 ..< 1000 select "bad gateway ") + "</html>");
        return response;
    }

    // Two tool calls streamed in fragments, ending with a `tool_calls` finish reason.
    resource function post tools/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":"assistant","tool_calls":[{"index":0,"id":"call_a",` +
                    string `"type":"function","function":{"name":"getWeather","arguments":""}}]}`),
            chatChunk(string `{"tool_calls":[{"index":0,"function":{"arguments":"{\"city\":"}}]}`),
            chatChunk(string `{"tool_calls":[{"index":1,"id":"call_b","type":"function",` +
                    string `"function":{"name":"getTime","arguments":"{}"}}]}`),
            chatChunk(string `{"tool_calls":[{"index":0,"function":{"arguments":"\"Colombo\"}"}}]}`),
            chatChunkWithFinishReason("tool_calls"),
            "[DONE]"
        ]);
    }

    // A generation cut short part-way: content, then the error frame OpenAI emits in place of
    // the rest of the answer.
    resource function post midstreamerror/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":"assistant","content":"Partial"}`),
            string `{"error":{"message":"Rate limit reached for gpt-4-turbo","type":"rate_limit_error"}}`
        ]);
    }

    // A frame that is not JSON at all.
    resource function post malformed/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":"assistant","content":"Partial"}`),
            "{not json at all"
        ]);
    }

    // The stream ends part-way: content, but neither a finish reason nor `[DONE]`.
    resource function post truncated/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([chatChunk(string `{"role":"assistant","content":"Partial"}`)]);
    }

    // A finish reason is delivered but the `[DONE]` sentinel is not, as some OpenAI-compatible
    // gateways do. The response is complete, so this must not be reported as truncated.
    resource function post nodone/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":"assistant","content":"Hello"}`),
            chatChunkWithFinishReason("stop")
        ]);
    }

    // A frame whose `data` is plain text rather than JSON, as a gateway or proxy may send.
    resource function post plaintext/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":"assistant","content":"Partial"}`),
            "upstream connect error or disconnect/reset before headers"
        ]);
    }

    // A rejected request: the endpoint answers with a normal JSON error body, not a stream.
    resource function post unauthorized/chat/completions() returns http:Response {
        return unauthorizedResponse();
    }

    // Reasoning fragments under the name some OpenAI-compatible providers use.
    resource function post reasoning/chat/completions() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            chatChunk(string `{"role":"assistant","reasoning_content":"Let me think"}`),
            chatChunk(string `{"content":"42"}`),
            chatChunkWithFinishReason("stop"),
            "[DONE]"
        ]);
    }

    // ===== Responses API =====

    // Plain text answer, ending with the terminal lifecycle event carrying usage.
    resource function post text/responses(@http:Payload json payload)
            returns stream<http:SseEvent, error?>|error {
        test:assertEquals(check payload.'stream, true, "Streaming requests must set 'stream'");
        test:assertEquals(check payload.store, false, "Streaming requests must not store the response");
        return sseEvents([
            string `{"type":"response.created","response":{"status":"in_progress"}}`,
            string `{"type":"response.output_item.added","output_index":0,` +
                string `"item":{"type":"message","id":"msg_1"}}`,
            string `{"type":"response.output_text.delta","output_index":0,"delta":"Hello"}`,
            string `{"type":"response.output_text.delta","output_index":0,"delta":" world"}`,
            string `{"type":"response.output_text.done","output_index":0,"text":"Hello world"}`,
            responsesCompleted()
        ]);
    }

    // A reasoning item ahead of two tool calls, so the Responses `output_index` and the dense
    // tool-call index the `ai` module expects deliberately disagree.
    resource function post tools/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            string `{"type":"response.output_item.added","output_index":0,` +
                string `"item":{"type":"reasoning","id":"rs_1"}}`,
            string `{"type":"response.reasoning_summary_text.delta","output_index":0,` +
                string `"delta":"Checking the weather"}`,
            string `{"type":"response.output_item.added","output_index":1,` +
                string `"item":{"type":"function_call","id":"fc_1","call_id":"call_a","name":"getWeather"}}`,
            string `{"type":"response.function_call_arguments.delta","output_index":1,` +
                string `"delta":"{\"city\":"}`,
            string `{"type":"response.output_item.added","output_index":2,` +
                string `"item":{"type":"function_call","id":"fc_2","call_id":"call_b","name":"getTime"}}`,
            string `{"type":"response.function_call_arguments.delta","output_index":2,"delta":"{}"}`,
            string `{"type":"response.function_call_arguments.delta","output_index":1,` +
                string `"delta":"\"Colombo\"}"}`,
            responsesCompleted()
        ]);
    }

    // A response with an id, and a reasoning summary in two parts.
    resource function post summaryparts/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            string `{"type":"response.created","response":{"id":"resp_1","status":"in_progress"}}`,
            string `{"type":"response.reasoning_summary_part.added","output_index":0,"summary_index":0}`,
            string `{"type":"response.reasoning_summary_text.delta","output_index":0,"summary_index":0,"delta":"First."}`,
            string `{"type":"response.reasoning_summary_part.added","output_index":0,"summary_index":1}`,
            string `{"type":"response.reasoning_summary_text.delta","output_index":0,"summary_index":1,"delta":"Second."}`,
            string `{"type":"response.output_text.delta","output_index":1,"delta":"Done"}`,
            responsesCompleted()
        ]);
    }

    // The model refuses.
    resource function post refusal/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            string `{"type":"response.refusal.delta","output_index":0,"delta":"I can't help with that."}`,
            responsesCompleted()
        ]);
    }

    // A gateway sends a Chat Completions-style error frame on the Responses stream.
    resource function post errorframe/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            string `{"error":{"message":"Upstream quota exceeded","type":"insufficient_quota"}}`
        ]);
    }

    // A server-side failure reported through the stream rather than the HTTP status.
    resource function post failed/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            string `{"type":"response.output_text.delta","output_index":0,"delta":"Partial"}`,
            string `{"type":"response.failed","response":{"status":"failed",` +
                string `"error":{"code":"server_error","message":"The model failed to generate a response"}}}`
        ]);
    }

    // A generation truncated by `max_output_tokens`.
    resource function post incomplete/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            string `{"type":"response.output_text.delta","output_index":0,"delta":"Partial"}`,
            string `{"type":"response.incomplete","response":{"status":"incomplete",` +
                string `"incomplete_details":{"reason":"max_output_tokens"},` +
                string `"usage":{"input_tokens":10,"output_tokens":5,"total_tokens":15}}}`
        ]);
    }

    // The standalone `error` event the Responses stream can emit.
    resource function post errorevent/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            string `{"type":"error","message":"Rate limit reached"}`
        ]);
    }

    // A server that doesn't know `stream_options` rejects a request carrying it with a 400, as some
    // OpenAI-compatible servers and older Azure OpenAI API versions do, and streams the same request without it.
    resource function post streamoptionsrejected/chat/completions(@http:Payload json payload)
            returns stream<http:SseEvent, error?>|http:Response|error {
        if payload is map<json> && payload.hasKey("stream_options") {
            http:Response response = new;
            response.statusCode = 400;
            response.setJsonPayload({'error: {message: "Unrecognized request argument supplied: stream_options",
                'type: "invalid_request_error"}});
            return response;
        }
        return sseEvents([
            chatChunk(string `{"role":"assistant","content":"Answered"}`),
            chatChunkWithFinishReason("stop"),
            "[DONE]"
        ]);
    }

    // A gateway that sends `[DONE]` on the Responses API before the response completed.
    resource function post donebeforecompleted/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            string `{"type":"response.output_text.delta","output_index":0,"delta":"Partial"}`,
            "[DONE]"
        ]);
    }

    // A compatible server that leaves `output_index` out of two function calls and their argument fragments.
    resource function post nooutputindex/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            string `{"type":"response.output_item.added","item":{"type":"function_call","call_id":"call_a","name":"getWeather"}}`,
            string `{"type":"response.function_call_arguments.delta","delta":"{\"city\":\"Paris\"}"}`,
            string `{"type":"response.output_item.added","item":{"type":"function_call","call_id":"call_b","name":"getTime"}}`,
            string `{"type":"response.function_call_arguments.delta","delta":"{}"}`,
            responsesCompleted()
        ]);
    }

    // An organization that is not verified cannot have reasoning summaries: OpenAI answers a request that
    // asks for one with a 400, and answers the same request without it normally.
    resource function post summaryrejected/responses(@http:Payload json payload)
            returns stream<http:SseEvent, error?>|http:Response|error {
        json|error summary = payload.reasoning.summary;
        if summary is string {
            http:Response response = new;
            response.statusCode = 400;
            response.setJsonPayload({'error: {message: "Your organization must be verified to generate reasoning " +
                "summaries. Please go to: https://platform.openai.com/settings/organization/general and click on " +
                "Verify Organization.", 'type: "invalid_request_error", param: "reasoning.summary"}});
            return response;
        }
        return sseEvents([
            string `{"type":"response.output_text.delta","output_index":0,"delta":"Answered"}`,
            responsesCompleted()
        ]);
    }

    // Rejects any request that asks for a reasoning summary, which `generateAsStream` must never do.
    resource function post nosummary/responses(@http:Payload json payload)
            returns stream<http:SseEvent, error?>|http:Response|error {
        json|error summary = payload.reasoning.summary;
        if summary is string {
            http:Response response = new;
            response.statusCode = 400;
            response.setJsonPayload({'error: {message: "A reasoning summary was requested but not wanted",
                'type: "invalid_request_error"}});
            return response;
        }
        return sseEvents([
            string `{"type":"response.output_text.delta","output_index":0,"delta":"Answered"}`,
            responsesCompleted()
        ]);
    }

    // Any other 400 about the request itself.
    resource function post badrequest/responses() returns http:Response {
        http:Response response = new;
        response.statusCode = 400;
        response.setJsonPayload({'error: {message: "Unsupported parameter: 'max_output_tokens'", 'type: "invalid_request_error"}});
        return response;
    }

    // The stream ends part-way: text, but no `response.completed`.
    resource function post truncated/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([string `{"type":"response.output_text.delta","output_index":0,"delta":"Partial"}`]);
    }

    // A frame whose `data` is plain text rather than JSON.
    resource function post plaintext/responses() returns stream<http:SseEvent, error?>|error {
        return sseEvents([
            string `{"type":"response.output_text.delta","output_index":0,"delta":"Partial"}`,
            "upstream connect error or disconnect/reset before headers"
        ]);
    }

    resource function post unauthorized/responses() returns http:Response {
        return unauthorizedResponse();
    }
}

# Wraps each payload as the `data` of one Server-Sent Event.
#
# + payloads - The `data` payloads to emit, in order
# + return - The event stream the mock endpoint answers with
// The last request `capture/chat/completions` received.
isolated json capturedStreamRequest = ();

isolated function sseEvents(string[] payloads) returns stream<http:SseEvent, error?> {
    http:SseEvent[] events = from string payload in payloads
        select {data: payload};
    return events.toStream();
}

# Builds one `chat.completion.chunk` frame around the given delta.
#
# + delta - The `delta` object as a JSON string
# + return - The frame's `data` payload
isolated function chatChunk(string delta) returns string =>
    string `{"id":"chatcmpl-1","object":"chat.completion.chunk","created":1,"model":"gpt-4-turbo",` +
        string `"choices":[{"index":0,"delta":${delta},"finish_reason":null}]}`;

# Builds the terminal `chat.completion.chunk` frame carrying a finish reason.
#
# + finishReason - The wire finish reason
# + return - The frame's `data` payload
isolated function chatChunkWithFinishReason(string finishReason) returns string =>
    string `{"id":"chatcmpl-1","object":"chat.completion.chunk","created":1,"model":"gpt-4-turbo",` +
        string `"choices":[{"index":0,"delta":{},"finish_reason":"${finishReason}"}]}`;

# The terminal Responses lifecycle event, carrying usage.
#
# + return - The event's `data` payload
isolated function responsesCompleted() returns string =>
    string `{"type":"response.completed","response":{"status":"completed",` +
        string `"usage":{"input_tokens":10,"output_tokens":5,"total_tokens":15}}}`;

# The JSON error body OpenAI answers a rejected request with.
#
# + return - A 401 response carrying the usual error envelope
isolated function unauthorizedResponse() returns http:Response {
    http:Response response = new;
    response.statusCode = http:STATUS_UNAUTHORIZED;
    response.setJsonPayload({
        'error: {
            message: "Incorrect API key provided",
            'type: "invalid_request_error",
            code: "invalid_api_key"
        }
    });
    return response;
}
