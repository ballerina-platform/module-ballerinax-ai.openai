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
import ballerina/ai.observe;
import ballerina/http;
import ballerina/test;
import ballerinax/openai.chat;
import ballerinax/openai.responses;

// ===================================================================
// Shared test fixtures
// ===================================================================

final ai:ChatCompletionFunctions[] sampleTools = [
    {
        name: "get_weather",
        description: "Get the weather for a city",
        parameters: {
            "type": "object",
            "properties": {"city": {"type": "string"}},
            "required": ["city"]
        }
    },
    {
        name: "get_time",
        description: "Get the current time"
    }
];

// ===================================================================
// model-provider.bal standalone function unit tests
// ===================================================================

@test:Config
function testSupportsReasoning() {
    test:assertTrue(supportsReasoning(GPT_5_2));
    test:assertTrue(supportsReasoning(GPT_5_4_MINI));
    test:assertTrue(supportsReasoning(GPT_5_6_SOL));
    test:assertTrue(supportsReasoning(GPT_5_5_PRO));
    test:assertTrue(supportsReasoning(GPT_5_6_LUNA));
    test:assertTrue(supportsReasoning(GPT_6_ASTRA));
    test:assertTrue(supportsReasoning(GPT_6_1_TERRA));
    test:assertTrue(supportsReasoning(GPT_6_2_ASTRA));
    test:assertTrue(supportsReasoning(GPT_6_2_SOL));
    test:assertTrue(supportsReasoning(GPT_6_3_ASTRA));
    test:assertFalse(supportsReasoning(GPT_4O));
    test:assertFalse(supportsReasoning(GPT_4_1));
}

@test:Config
function testValidateReasoningEffortAcceptsSupportedEfforts() {
    test:assertTrue(validateReasoningEffort(GPT_5_1, NONE) is ());
    test:assertTrue(validateReasoningEffort(GPT_5_2, XHIGH) is ());
    test:assertTrue(validateReasoningEffort(GPT_5_2_PRO, HIGH) is ());
    test:assertTrue(validateReasoningEffort(GPT_5_6_SOL, XHIGH) is ());
    test:assertTrue(validateReasoningEffort(GPT_6_ASTRA, XHIGH) is ());
    test:assertTrue(validateReasoningEffort(GPT_6_1_TERRA, NONE) is ());
    test:assertTrue(validateReasoningEffort(GPT_6_LUNA, NONE) is ());
    test:assertTrue(validateReasoningEffort(GPT_6_2_ASTRA, HIGH) is ());
    test:assertTrue(validateReasoningEffort(GPT_6_2_SOL, LOW) is ());
    test:assertTrue(validateReasoningEffort(GPT_6_3_ASTRA, XHIGH) is ());
    // No reasoning effort at all is always valid.
    test:assertTrue(validateReasoningEffort(GPT_4O, ()) is ());
    test:assertTrue(validateReasoningEffort(GPT_6_3_ASTRA, ()) is ());
}

@test:Config
function testValidateReasoningEffortRejectsUnsupportedEfforts() {
    // gpt-5.1 does not accept `xhigh`.
    test:assertTrue(validateReasoningEffort(GPT_5_1, XHIGH) is ai:Error);
    // The `*-pro` models do not accept the lower levels.
    test:assertTrue(validateReasoningEffort(GPT_5_2_PRO, LOW) is ai:Error);
    test:assertTrue(validateReasoningEffort(GPT_5_5_PRO, NONE) is ai:Error);
    // gpt-6-astra, gpt-6.1-sol, gpt-6.2-astra, gpt-6.2-sol and gpt-6.3-astra cannot disable reasoning.
    test:assertTrue(validateReasoningEffort(GPT_6_ASTRA, NONE) is ai:Error);
    test:assertTrue(validateReasoningEffort(GPT_6_1_SOL, NONE) is ai:Error);
    test:assertTrue(validateReasoningEffort(GPT_6_2_ASTRA, NONE) is ai:Error);
    test:assertTrue(validateReasoningEffort(GPT_6_2_SOL, NONE) is ai:Error);
    test:assertTrue(validateReasoningEffort(GPT_6_3_ASTRA, NONE) is ai:Error);
    // `minimal` was accepted only by the shut-down gpt-5 generation, so no listed model accepts it.
    test:assertTrue(validateReasoningEffort(GPT_5_1, MINIMAL) is ai:Error);
    test:assertTrue(validateReasoningEffort(GPT_6_SOL, MINIMAL) is ai:Error);
    test:assertTrue(validateReasoningEffort(GPT_6_3_ASTRA, MINIMAL) is ai:Error);
}

@test:Config
function testValidateChatCompletionsToolCall() {
    // Models without a Chat Completions tool-calling restriction.
    test:assertTrue(validateChatCompletionsToolCall(GPT_4_1, ()) is ());
    test:assertTrue(validateChatCompletionsToolCall(GPT_5_5, MEDIUM) is ());
    // gpt-6-astra, gpt-6.1-sol/terra, gpt-6.2-astra/sol and gpt-6.3-astra need the Responses API for
    // tools, whatever the effort.
    test:assertTrue(validateChatCompletionsToolCall(GPT_6_ASTRA, HIGH) is ai:Error);
    test:assertTrue(validateChatCompletionsToolCall(GPT_6_1_SOL, ()) is ai:Error);
    test:assertTrue(validateChatCompletionsToolCall(GPT_6_1_TERRA, NONE) is ai:Error);
    test:assertTrue(validateChatCompletionsToolCall(GPT_6_2_ASTRA, HIGH) is ai:Error);
    test:assertTrue(validateChatCompletionsToolCall(GPT_6_2_SOL, ()) is ai:Error);
    test:assertTrue(validateChatCompletionsToolCall(GPT_6_3_ASTRA, XHIGH) is ai:Error);
    // The gpt-5.6 family and gpt-6-sol/luna accept tools only with reasoning disabled.
    test:assertTrue(validateChatCompletionsToolCall(GPT_5_6, NONE) is ());
    test:assertTrue(validateChatCompletionsToolCall(GPT_5_6, ()) is ai:Error);
    test:assertTrue(validateChatCompletionsToolCall(GPT_5_6_SOL, NONE) is ());
    test:assertTrue(validateChatCompletionsToolCall(GPT_5_6_TERRA, LOW) is ai:Error);
    test:assertTrue(validateChatCompletionsToolCall(GPT_5_6_LUNA, MEDIUM) is ai:Error);
    test:assertTrue(validateChatCompletionsToolCall(GPT_6_SOL, NONE) is ());
    test:assertTrue(validateChatCompletionsToolCall(GPT_6_LUNA, NONE) is ());
    test:assertTrue(validateChatCompletionsToolCall(GPT_6_SOL, ()) is ai:Error);
    test:assertTrue(validateChatCompletionsToolCall(GPT_6_LUNA, LOW) is ai:Error);
}

@test:Config
function testValidateApiType() {
    // Responses-only models are rejected on the Chat Completions API.
    OPEN_AI_MODEL_NAMES[] responsesOnlyModels = [GPT_5_2_PRO, GPT_5_3_CODEX, GPT_5_4_PRO, GPT_5_5_PRO];
    foreach OPEN_AI_MODEL_NAMES model in responsesOnlyModels {
        test:assertTrue(validateApiType(model, CHAT_COMPLETIONS) is ai:Error, model);
        test:assertTrue(validateApiType(model, RESPONSES) is (), model);
    }
    // Other models are available on both APIs.
    test:assertTrue(validateApiType(GPT_5_5, CHAT_COMPLETIONS) is ());
    test:assertTrue(validateApiType(GPT_6_2_ASTRA, CHAT_COMPLETIONS) is ());
    test:assertTrue(validateApiType(GPT_6_2_SOL, CHAT_COMPLETIONS) is ());
    test:assertTrue(validateApiType(GPT_6_3_ASTRA, CHAT_COMPLETIONS) is ());
}

@test:Config
function testInitFailsForResponsesOnlyModelOnChatCompletions() {
    ModelProvider|ai:Error result = new (API_KEY, GPT_5_3_CODEX, SERVICE_URL);
    if result !is ai:Error {
        test:assertFail("Expected initialization to fail for a Responses-only model on the Chat Completions API");
    }
    test:assertTrue(result.message().includes("available only through the Responses API"), result.message());
}

@test:Config
function testValidateReasoningEffortRejectsNonReasoningModels() {
    ai:Error? result = validateReasoningEffort(GPT_4O, LOW);
    if result !is ai:Error {
        test:assertFail("Expected an error for a model that does not support reasoning");
    }
    test:assertTrue(result.message().includes("does not support the 'reasoningEffort' configuration"), result.message());
}

@test:Config
function testInitFailsForUnsupportedReasoningEffort() {
    ModelProvider|ai:Error result = new (API_KEY, GPT_6_3_ASTRA, SERVICE_URL, reasoningEffort = NONE);
    if result !is ai:Error {
        test:assertFail("Expected initialization to fail for an unsupported reasoning effort");
    }
    test:assertTrue(result.message().includes("does not support the reasoning effort"), result.message());
}

@test:Config
function testGetChatMessageStringContentWithString() returns ai:Error? {
    string content = check getChatMessageStringContent("plain string");
    test:assertEquals(content, "plain string");
}

@test:Config
function testGetChatMessageStringContentWithTextDocument() returns ai:Error? {
    ai:TextDocument doc = {content: "document body"};
    string content = check getChatMessageStringContent(`Consider this: ${doc} end`);
    test:assertTrue(content.includes("document body"));
    test:assertTrue(content.includes("Consider this:"));
}

@test:Config
function testGetChatMessageStringContentWithTextChunk() returns ai:Error? {
    ai:TextChunk chunk = {content: "chunk body"};
    string content = check getChatMessageStringContent(`Chunk: ${chunk} end`);
    test:assertTrue(content.includes("chunk body"));
}

@test:Config
function testGetChatMessageStringContentWithTextDocumentArray() returns ai:Error? {
    ai:TextDocument[] docs = [{content: "doc one"}, {content: "doc two"}];
    string content = check getChatMessageStringContent(`Docs: ${docs} end`);
    test:assertTrue(content.includes("doc one"));
    test:assertTrue(content.includes("doc two"));
}

@test:Config
function testGetChatMessageStringContentWithTextChunkArray() returns ai:Error? {
    ai:TextChunk[] chunks = [{content: "chunk one"}, {content: "chunk two"}];
    string content = check getChatMessageStringContent(`Chunks: ${chunks} end`);
    test:assertTrue(content.includes("chunk one"));
    test:assertTrue(content.includes("chunk two"));
}

@test:Config
function testGetChatMessageStringContentWithNonTextDocumentFails() {
    ai:ImageDocument img = {content: "https://example.com/image.jpg"};
    string|ai:Error content = getChatMessageStringContent(`Image: ${img}`);
    test:assertTrue(content is ai:Error);
    if content is ai:Error {
        test:assertTrue(content.message().includes("Only Text Documents are currently supported."));
    }
}

@test:Config
function testGetChatMessageStringContentWithScalarInsertion() returns ai:Error? {
    int count = 5;
    string content = check getChatMessageStringContent(`Count is ${count} items`);
    test:assertEquals(content, "Count is 5 items");
}

@test:Config
function testConvertMessageToJsonArray() returns ai:Error? {
    ai:ChatMessage[] messages = [
        <ai:ChatSystemMessage>{role: "system", content: "sys"},
        <ai:ChatUserMessage>{role: "user", content: "hi"},
        <ai:ChatAssistantMessage>{role: "assistant", content: "hello"}
    ];
    json result = check convertMessageToJson(messages);
    test:assertTrue(result is json[]);
    json[] arr = <json[]>result;
    test:assertEquals(arr.length(), 3);
}

@test:Config
function testConvertMessageToJsonSingleUser() returns ai:Error? {
    ai:ChatUserMessage msg = {role: "user", content: "hi there"};
    json result = check convertMessageToJson(msg);
    map<json> obj = <map<json>>result;
    test:assertEquals(obj["role"], "user");
    test:assertEquals(obj["content"], "hi there");
}

@test:Config
function testConvertMessageToJsonSingleAssistant() returns ai:Error? {
    ai:ChatAssistantMessage msg = {role: "assistant", content: "hi"};
    json result = check convertMessageToJson(msg);
    // Assistant messages are returned as-is.
    test:assertEquals(result, msg.toJson());
}

// ===================================================================
// provider_utils.bal unit tests
// ===================================================================

@test:Config
function testGenerateJsonObjectSchemaAlreadyObject() {
    map<json> schema = {"type": "object", "properties": {"a": {"type": "string"}}};
    ResponseSchema result = generateJsonObjectSchema(schema);
    test:assertTrue(result.isOriginallyJsonObject);
    test:assertEquals(result.schema, schema);
}

@test:Config
function testGenerateJsonObjectSchemaWrapsNonObject() {
    map<json> schema = {"type": "integer", "title": "Rating"};
    ResponseSchema result = generateJsonObjectSchema(schema);
    test:assertFalse(result.isOriginallyJsonObject);
    test:assertEquals(result.schema["type"], "object");
    map<json> props = <map<json>>result.schema["properties"];
    test:assertTrue(props.hasKey("result"));
    // Metadata field is preserved at the top level.
    test:assertEquals(result.schema["title"], "Rating");
}

@test:Config
function testParseResponseAsTypeWrapped() returns error? {
    anydata result = check parseResponseAsType("{\"result\": 7}", int, false);
    test:assertEquals(result, 7);
}

@test:Config
function testParseResponseAsTypeDirect() returns error? {
    anydata result = check parseResponseAsType("7", int, true);
    test:assertEquals(result, 7);
}

@test:Config
function testParseResponseAsTypeConversionError() {
    anydata|error result = parseResponseAsType("not-json", int, true);
    test:assertTrue(result is error);
}

@test:Config
function testParseResponseAsTypeWrappedConversionError() {
    anydata|error result = parseResponseAsType("{\"result\": \"abc\"}", int, false);
    test:assertTrue(result is error);
}

@test:Config
function testHandleParseResponseErrorConversion() {
    error e = error("some ConversionError happened");
    error result = handleParseResponseError(e);
    test:assertTrue(result.message().includes(ERROR_MESSAGE));
}

@test:Config
function testHandleParseResponseErrorPassthrough() {
    error e = error("some other unrelated error");
    error result = handleParseResponseError(e);
    test:assertEquals(result.message(), "some other unrelated error");
}

@test:Config
function testGetBase64EncodedString() returns ai:Error? {
    byte[] data = [72, 105];
    string encoded = check getBase64EncodedString(data);
    test:assertEquals(encoded, "SGk=");
}

@test:Config
function testBuildImageUrlWithValidUrl() returns ai:Error? {
    string url = check buildImageUrl("https://example.com/image.jpg", ());
    test:assertEquals(url, "https://example.com/image.jpg");
}

@test:Config
function testBuildImageUrlWithBytes() returns ai:Error? {
    byte[] data = [72, 105];
    string url = check buildImageUrl(data, "image/png");
    test:assertEquals(url, "data:image/png;base64,SGk=");
}

@test:Config
function testBuildImageUrlWithBytesDefaultMime() returns ai:Error? {
    byte[] data = [72, 105];
    string url = check buildImageUrl(data, ());
    test:assertEquals(url, "data:image/*;base64,SGk=");
}

@test:Config
function testBuildImageUrlWithInvalidUrl() {
    string|ai:Error url = buildImageUrl("not-a-valid-url", ());
    test:assertTrue(url is ai:Error);
    if url is ai:Error {
        test:assertTrue(url.message().includes("Must be a valid URL"));
    }
}

@test:Config
function testBuildTextContentPartEmpty() {
    TextContentPart? part = buildTextContentPart("");
    test:assertTrue(part is ());
}

@test:Config
function testBuildTextContentPartNonEmpty() {
    TextContentPart? part = buildTextContentPart("hello");
    test:assertTrue(part is TextContentPart);
    if part is TextContentPart {
        test:assertEquals(part.text, "hello");
    }
}

@test:Config
function testConvertFunctionsToCompletionTools() {
    chat:ChatCompletionTool[] tools = convertFunctionsToCompletionTools(sampleTools);
    test:assertEquals(tools.length(), 2);
    test:assertEquals(tools[0].'function.name, "get_weather");
    // Tool without parameters gets an empty parameter map.
    test:assertEquals(tools[1].'function.name, "get_time");
}

@test:Config
function testGetExpectedResponseSchema() returns ai:Error? {
    ResponseSchema schema = check getExpectedResponseSchema(int);
    test:assertFalse(schema.isOriginallyJsonObject);
    test:assertEquals(schema.schema["type"], "object");
}

@test:Config
function testGetGetResultsTool() returns ai:Error? {
    chat:ChatCompletionTool[] tools = check getGetResultsTool({"type": "object", "properties": {}});
    test:assertEquals(tools.length(), 1);
    test:assertEquals(tools[0].'function.name, GET_RESULTS_TOOL);
}

@test:Config
function testGetGetResultsToolChoice() {
    chat:ChatCompletionNamedToolChoice choice = getGetResultsToolChoice();
    test:assertEquals(choice.'function.name, GET_RESULTS_TOOL);
}

// ===================================================================
// responses_utils.bal unit tests
// ===================================================================

@test:Config
function testConvertToResponsesInputSingleUserMessage() returns ai:Error? {
    ai:ChatUserMessage msg = {role: "user", content: "hello"};
    [responses:InputParam, string?] [items, instructions] =
        check convertToResponsesInput(msg);
    test:assertTrue(instructions is ());
    responses:InputItem[] itemArr = <responses:InputItem[]>items;
    test:assertEquals(itemArr.length(), 1);
}

@test:Config
function testConvertToResponsesInputWithSystemUserAssistantFunction() returns ai:Error? {
    ai:ChatMessage[] messages = [
        <ai:ChatSystemMessage>{role: "system", content: "You are helpful."},
        <ai:ChatUserMessage>{role: "user", content: "Weather?"},
        <ai:ChatAssistantMessage>{
            role: "assistant",
            content: "Let me check.",
            toolCalls: [{id: "call_1", name: "get_weather", arguments: {"city": "London"}}]
        },
        <ai:ChatFunctionMessage>{role: "function", name: "get_weather", id: "call_1", content: "sunny"}
    ];
    [responses:InputParam, string?] [items, instructions] =
        check convertToResponsesInput(messages);
    test:assertEquals(instructions, "You are helpful.");
    responses:InputItem[] itemArr = <responses:InputItem[]>items;
    // user + assistant-content + function_call + function_call_output = 4
    test:assertEquals(itemArr.length(), 4);
}

@test:Config
function testConvertToResponsesInputWithNilToolCallArguments() returns ai:Error? {
    // `ai:FunctionCall.arguments` is nilable; a nil value must serialize to "{}" and never to "null".
    ai:ChatMessage[] messages = [
        <ai:ChatUserMessage>{role: "user", content: "Ping?"},
        <ai:ChatAssistantMessage>{
            role: "assistant",
            toolCalls: [{id: "call_1", name: "ping", arguments: ()}]
        }
    ];
    [responses:InputParam, string?] [items, _] = check convertToResponsesInput(messages);
    responses:InputItem[] itemArr = <responses:InputItem[]>items;
    responses:FunctionToolCall call = <responses:FunctionToolCall>itemArr[1];
    test:assertEquals(call.arguments, "{}");
}

@test:Config
function testConvertToResponsesInputWithParallelToolCalls() returns ai:Error? {
    // A single assistant turn carrying two tool calls must produce one `function_call`
    // input item per call, each paired with its own `function_call_output`.
    ai:ChatMessage[] messages = [
        <ai:ChatUserMessage>{role: "user", content: "Weather and time?"},
        <ai:ChatAssistantMessage>{
            role: "assistant",
            toolCalls: [
                {id: "call_weather", name: "getWeather", arguments: {"city": "London"}},
                {id: "call_time", name: "getTime", arguments: {"city": "London"}}
            ]
        },
        <ai:ChatFunctionMessage>{role: "function", name: "getWeather", id: "call_weather", content: "sunny"},
        <ai:ChatFunctionMessage>{role: "function", name: "getTime", id: "call_time", content: "10:00"}
    ];
    [responses:InputParam, string?] [items, _] =
        check convertToResponsesInput(messages);
    responses:InputItem[] itemArr = <responses:InputItem[]>items;
    // user + 2 function_call + 2 function_call_output = 5
    test:assertEquals(itemArr.length(), 5);

    responses:FunctionToolCall firstCall = <responses:FunctionToolCall>itemArr[1];
    test:assertEquals(firstCall.name, "getWeather");
    test:assertEquals(firstCall.call_id, "call_weather");
    responses:FunctionToolCall secondCall = <responses:FunctionToolCall>itemArr[2];
    test:assertEquals(secondCall.name, "getTime");
    test:assertEquals(secondCall.call_id, "call_time");
}

@test:Config
function testConvertToResponsesInputGeneratesDistinctIdsForRepeatedToolWithoutIds() returns ai:Error? {
    // When a tool call carries no id, the generated `call_id` must still be unique per call: two calls to
    // the same tool in one turn previously collapsed onto a single id, which OpenAI rejects. Each output
    // must line up with the call at the same occurrence index for that tool name.
    ai:ChatMessage[] messages = [
        <ai:ChatUserMessage>{role: "user", content: "Weather in London and Paris?"},
        <ai:ChatAssistantMessage>{
            role: "assistant",
            toolCalls: [
                {name: "getWeather", arguments: {"city": "London"}},
                {name: "getWeather", arguments: {"city": "Paris"}}
            ]
        },
        <ai:ChatFunctionMessage>{role: "function", name: "getWeather", content: "sunny"},
        <ai:ChatFunctionMessage>{role: "function", name: "getWeather", content: "rainy"}
    ];
    [responses:InputParam, string?] [items, _] =
        check convertToResponsesInput(messages);
    responses:InputItem[] itemArr = <responses:InputItem[]>items;
    test:assertEquals(itemArr.length(), 5);

    responses:FunctionToolCall firstCall = <responses:FunctionToolCall>itemArr[1];
    responses:FunctionToolCall secondCall = <responses:FunctionToolCall>itemArr[2];
    test:assertEquals(firstCall.call_id, "call_getWeather_1");
    test:assertEquals(secondCall.call_id, "call_getWeather_2");
    test:assertNotEquals(firstCall.call_id, secondCall.call_id);

    responses:FunctionCallOutputItemParam firstOutput = <responses:FunctionCallOutputItemParam>itemArr[3];
    responses:FunctionCallOutputItemParam secondOutput = <responses:FunctionCallOutputItemParam>itemArr[4];
    test:assertEquals(firstOutput.call_id, firstCall.call_id);
    test:assertEquals(secondOutput.call_id, secondCall.call_id);
}

@test:Config
function testSynthesizedToolCallIdCountsPerName() {
    ToolCallIdRegistry registry = {};
    test:assertEquals(issueToolCallId("getWeather", (), registry), "call_getWeather_1");
    test:assertEquals(issueToolCallId("getWeather", (), registry), "call_getWeather_2");
    // Counters are tracked per tool name, so an unrelated tool starts back at 1.
    test:assertEquals(issueToolCallId("getTime", (), registry), "call_getTime_1");
    test:assertEquals(issueToolCallId("getWeather", (), registry), "call_getWeather_3");
}

@test:Config
function testToolResultClaimsTheIdOfTheCallItAnswers() {
    ToolCallIdRegistry registry = {};
    // The call carries a real id and the result does not: the result must still answer that
    // id, not a separately synthesized one.
    string issued = issueToolCallId("getWeather", "call_abc123", registry);
    test:assertEquals(issued, "call_abc123");
    test:assertEquals(claimToolCallId("getWeather", (), registry), "call_abc123");
}

@test:Config
function testToolResultsClaimIdsInOrderPerName() {
    ToolCallIdRegistry registry = {};
    string first = issueToolCallId("getWeather", "call_real", registry);
    string second = issueToolCallId("getWeather", (), registry);
    string other = issueToolCallId("getTime", (), registry);
    test:assertEquals(second, "call_getWeather_1");
    test:assertEquals(claimToolCallId("getWeather", (), registry), first);
    test:assertEquals(claimToolCallId("getWeather", (), registry), second);
    test:assertEquals(claimToolCallId("getTime", (), registry), other);
}

@test:Config
function testToolResultWithoutAMatchingCallGetsAUniqueId() {
    ToolCallIdRegistry registry = {};
    test:assertEquals(claimToolCallId("getWeather", (), registry), "call_getWeather_1");
    test:assertEquals(claimToolCallId("getWeather", (), registry), "call_getWeather_2");
}

@test:Config
function testToolResultWithItsOwnIdKeepsThePointerInStep() {
    ToolCallIdRegistry registry = {};
    string first = issueToolCallId("getWeather", (), registry);
    string second = issueToolCallId("getWeather", (), registry);
    // The first result names the call it answers; the second, with no id of its own, must
    // then pair with the *second* call rather than re-claiming the first.
    test:assertEquals(claimToolCallId("getWeather", first, registry), first);
    test:assertEquals(claimToolCallId("getWeather", (), registry), second);
}

@test:Config
function testConvertResponsesOutputToAssistantMessageParallelToolCalls() returns ai:Error? {
    ai:ChatAssistantMessage msg = check convertResponsesOutputToAssistantMessage(
            buildParallelFunctionCallResponse());
    ai:FunctionCall[]? toolCalls = msg.toolCalls;
    test:assertTrue(toolCalls is ai:FunctionCall[]);
    ai:FunctionCall[] functionCalls = <ai:FunctionCall[]>toolCalls;
    test:assertEquals(functionCalls.length(), 2);
    test:assertEquals(functionCalls[0].id, "call_weather");
    test:assertEquals(functionCalls[0].name, "getWeather");
    test:assertEquals(functionCalls[0].arguments, {"city": "London"});
    test:assertEquals(functionCalls[1].id, "call_time");
    test:assertEquals(functionCalls[1].name, "getTime");
    test:assertEquals(functionCalls[1].arguments, {"city": "London"});
}

@test:Config
function testConvertToResponsesInputAssistantWithoutToolCalls() returns ai:Error? {
    ai:ChatMessage[] messages = [
        <ai:ChatAssistantMessage>{role: "assistant", content: "just text"}
    ];
    [responses:InputParam, string?] [items, _] =
        check convertToResponsesInput(messages);
    responses:InputItem[] itemArr = <responses:InputItem[]>items;
    test:assertEquals(itemArr.length(), 1);
}

@test:Config
function testConvertToResponsesTools() {
    responses:FunctionTool[] tools = convertToResponsesTools(sampleTools);
    test:assertEquals(tools.length(), 2);
    test:assertEquals(tools[0].name, "get_weather");
    test:assertEquals(tools[0].strict, false);
}

@test:Config
function testConvertResponsesOutputToAssistantMessageText() returns ai:Error? {
    responses:Response response = buildTextResponse("Hello there");
    ai:ChatAssistantMessage msg = check convertResponsesOutputToAssistantMessage(response);
    test:assertEquals(msg.content, "Hello there");
}

@test:Config
function testConvertResponsesOutputToAssistantMessageToolCall() returns ai:Error? {
    responses:Response response = buildFunctionCallResponse("get_weather", "{\"city\": \"Paris\"}", "call_9");
    ai:ChatAssistantMessage msg = check convertResponsesOutputToAssistantMessage(response);
    ai:FunctionCall[]? toolCalls = msg.toolCalls;
    test:assertTrue(toolCalls is ai:FunctionCall[]);
    if toolCalls is ai:FunctionCall[] {
        test:assertEquals(toolCalls[0].name, "get_weather");
        test:assertEquals(toolCalls[0].arguments, {"city": "Paris"});
    }
}

@test:Config
function testConvertResponsesOutputToAssistantMessageEmpty() {
    responses:Response response = buildEmptyResponse();
    ai:ChatAssistantMessage|ai:Error msg = convertResponsesOutputToAssistantMessage(response);
    test:assertTrue(msg is ai:Error);
    if msg is ai:Error {
        test:assertTrue(msg.message().includes("Empty response from the model"));
    }
}

@test:Config
function testConvertResponsesOutputToAssistantMessageMalformedArgs() {
    responses:Response response = buildFunctionCallResponse("get_weather", "not valid json", "call_x");
    ai:ChatAssistantMessage|ai:Error msg = convertResponsesOutputToAssistantMessage(response);
    test:assertTrue(msg is ai:Error);
}

@test:Config
function testConvertContentPartsForResponses() {
    DocumentContentPart[] parts = [
        {'type: "text", text: "some text"},
        {'type: "image_url", image_url: {url: "https://example.com/i.jpg"}}
    ];
    responses:InputContent[] result = convertContentPartsForResponses(parts);
    test:assertEquals(result.length(), 2);
    responses:InputContent first = result[0];
    test:assertTrue(first is responses:InputTextContent);
    responses:InputContent second = result[1];
    test:assertTrue(second is responses:InputImageContent);
}

// Results that name their calls explicitly can arrive in any order; a result without an id then takes the
// call that is still unanswered, not one an earlier result already answered.
@test:Config
function testToolResultWithoutAnIdSkipsCallsAlreadyAnswered() {
    ToolCallIdRegistry registry = {reserved: {"call_a": true, "call_b": true}};
    string a = issueToolCallId("getWeather", "call_a", registry);
    string b = issueToolCallId("getWeather", "call_b", registry);
    string missing = issueToolCallId("getWeather", (), registry);
    test:assertEquals(claimToolCallId("getWeather", b, registry), "call_b");
    test:assertEquals(claimToolCallId("getWeather", a, registry), "call_a");
    test:assertEquals(claimToolCallId("getWeather", (), registry), missing);
}

// A result without an id that comes before the result naming a call explicitly must not take that call.
@test:Config
function testConvertToResponsesInputReservesExplicitResultIds() returns ai:Error? {
    ai:ChatMessage[] messages = [
        <ai:ChatUserMessage>{role: "user", content: "Weather in London and Paris?"},
        <ai:ChatAssistantMessage>{
            role: "assistant",
            toolCalls: [
                {name: "getWeather", arguments: {"city": "London"}, id: "call_real"},
                {name: "getWeather", arguments: {"city": "Paris"}}
            ]
        },
        <ai:ChatFunctionMessage>{role: "function", name: "getWeather", content: "rainy"},
        <ai:ChatFunctionMessage>{role: "function", name: "getWeather", content: "sunny", id: "call_real"}
    ];
    [responses:InputParam, string?] [items, _] = check convertToResponsesInput(messages);
    responses:InputItem[] itemArr = <responses:InputItem[]>items;
    responses:FunctionToolCall secondCall = <responses:FunctionToolCall>itemArr[2];
    responses:FunctionCallOutputItemParam firstOutput = <responses:FunctionCallOutputItemParam>itemArr[3];
    responses:FunctionCallOutputItemParam secondOutput = <responses:FunctionCallOutputItemParam>itemArr[4];
    test:assertEquals(firstOutput.call_id, secondCall.call_id);
    test:assertEquals(secondOutput.call_id, "call_real");
}

// Replays SSE events and records whether the stream was closed.
class RecordingSseIterator {
    private final http:SseEvent[] events;
    boolean closed = false;

    function init(http:SseEvent[] events) {
        self.events = events;
    }

    public isolated function next() returns record {|http:SseEvent value;|}|error? {
        if self.events.length() == 0 {
            return ();
        }
        return {value: self.events.shift()};
    }

    public isolated function close() returns error? {
        self.closed = true;
    }
}

// A stream that ends with an error releases its HTTP response, without the caller having to call `close()`.
@test:Config {dataProvider: terminalStreamCases}
function testChatStreamReleasesTheResponseWhenItEnds(http:SseEvent[] events, boolean fails) {
    RecordingSseIterator sseSource = new (events);
    OpenAiChunkIterator iterator = new (new stream<http:SseEvent, error?>(sseSource), observe:createChatSpan("gpt-4o"));
    record {|ai:ChatMessageChunk value;|}|ai:Error? next = iterator.next();
    while next is record {|ai:ChatMessageChunk value;|} {
        next = iterator.next();
    }
    test:assertEquals(next is ai:Error, fails);
    test:assertTrue(sseSource.closed, "the source stream must be closed when the stream ends");
}

function terminalStreamCases() returns map<[http:SseEvent[], boolean]> => {
    "an error frame": [[{data: "{\"error\":{\"message\":\"boom\"}}"}], true],
    "a malformed frame": [[{data: "{not-json"}], true],
    "a stream cut short": [[], true],
    "[DONE]": [[{data: "[DONE]"}], false]
};

// Synthesized ids stay within OpenAI's 40-character limit, and long names that shorten alike still get distinct ids.
@test:Config
function testSynthesizedToolCallIdsFitTheLengthLimit() {
    ToolCallIdRegistry registry = {};
    string first = issueToolCallId("github_create_pull_request_review_comment", (), registry);
    string second = issueToolCallId("github_create_pull_request_review_thread", (), registry);
    test:assertTrue(first.length() <= 40, first);
    test:assertTrue(second.length() <= 40, second);
    test:assertNotEquals(first, second);
}

// The caller closing the stream early releases the response, and the stream then ends.
@test:Config
function testChatStreamCloseReleasesTheResponse() returns ai:Error? {
    RecordingSseIterator sseSource = new ([
        {data: string `{"id":"c","choices":[{"index":0,"delta":{"content":"Hi"}}]}`},
        {data: string `{"id":"c","choices":[{"index":0,"delta":{"content":" there"}}]}`}
    ]);
    stream<ai:ChatMessageChunk, ai:Error?> chunks = new (new OpenAiChunkIterator(
            new stream<http:SseEvent, error?>(sseSource), observe:createChatSpan("gpt-4o")));
    _ = check chunks.next();
    check chunks.close();
    test:assertTrue(sseSource.closed);
}

// The Responses stream releases its response however it ends, and a failed response is the same error type
// as on the non-streaming path.
@test:Config {dataProvider: terminalResponsesStreamCases}
function testResponsesStreamReleasesTheResponseWhenItEnds(http:SseEvent[] events, string expected) {
    RecordingSseIterator sseSource = new (events);
    ResponsesChunkIterator iterator = new (new stream<http:SseEvent, error?>(sseSource), observe:createChatSpan("gpt-4o"));
    record {|ai:ChatMessageChunk value;|}|ai:Error? next = iterator.next();
    while next is record {|ai:ChatMessageChunk value;|} {
        next = iterator.next();
    }
    match expected {
        "none" => {
            test:assertEquals(next, ());
        }
        "invalid" => {
            test:assertTrue(next is ai:LlmInvalidResponseError, next is error ? next.message() : "no error");
        }
        "connection" => {
            test:assertTrue(next is ai:LlmConnectionError, next is error ? next.message() : "no error");
        }
    }
    test:assertTrue(sseSource.closed, "the source stream must be closed when the stream ends");
}

function terminalResponsesStreamCases() returns map<[http:SseEvent[], string]> => {
    "an error event": [[{data: "{\"type\":\"error\",\"message\":\"boom\"}"}], "invalid"],
    "a failed response": [[{data: "{\"type\":\"response.failed\",\"response\":{\"status\":\"failed\"}}"}], "connection"],
    "a malformed frame": [[{data: "{not-json"}], "invalid"],
    "a stream cut short": [[], "invalid"],
    "a completed response": [[{data: "{\"type\":\"response.completed\",\"response\":{\"status\":\"completed\"}}"}], "none"]
};

// Closing a `generateAsStream` stream early closes the chunk stream that `ai:toTextStream` wraps, which ends the span
// and releases the HTTP response.
@test:Config
function testClosingATextStreamEarlyReleasesTheResponse() returns error? {
    RecordingSseIterator sseSource = new ([
        {data: string `{"id":"c","choices":[{"index":0,"delta":{"content":"Hi"}}]}`},
        {data: string `{"id":"c","choices":[{"index":0,"delta":{"content":" there"}}]}`}
    ]);
    stream<ai:ChatMessageChunk, ai:Error?> chunks = new (new OpenAiChunkIterator(
            new stream<http:SseEvent, error?>(sseSource), observe:createGenerateContentSpan("gpt-4o")));
    stream<string, ai:Error?> text = ai:toTextStream(chunks);
    record {|string value;|}? first = check text.next();
    test:assertEquals(first?.value, "Hi");
    check text.close();
    test:assertTrue(sseSource.closed, "closing the text stream must release the response");
}
