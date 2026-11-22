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
import ballerinax/openai.chat;
import ballerinax/openai.responses;

const decimal TEST_TOP_P = 0.9;
const TEST_PROMPT_CACHE_KEY = "test-agent-v1";
const TEST_SAFETY_IDENTIFIER = "user-7f3a9c";

final string[] & readonly REQUEST_OPTION_KEYS =
    ["top_p", "service_tier", "prompt_cache_key", "prompt_cache_retention", "prompt_cache_options",
        "safety_identifier"];

final ModelProvider chatOptionsProvider = check new (API_KEY, GPT_4_1, SERVICE_URL,
    topP = TEST_TOP_P, serviceTier = FLEX, promptCacheKey = TEST_PROMPT_CACHE_KEY,
    promptCacheRetention = EXTENDED, promptCacheTtl = THIRTY_MINUTES, safetyIdentifier = TEST_SAFETY_IDENTIFIER);

final ModelProvider responsesOptionsProvider = check new (API_KEY, GPT_4_1, SERVICE_URL, apiType = RESPONSES,
    topP = TEST_TOP_P, serviceTier = FLEX, promptCacheKey = TEST_PROMPT_CACHE_KEY,
    promptCacheRetention = EXTENDED, promptCacheTtl = THIRTY_MINUTES, safetyIdentifier = TEST_SAFETY_IDENTIFIER);

final ModelProvider responsesNoOptionsProvider = check new (API_KEY, GPT_4_1, SERVICE_URL, apiType = RESPONSES);

# Asserts, from inside the mock service, that every configured request option reached the request body.
#
# + payload - The request body received by the mock service
# + return - An error if the payload cannot be read
isolated function assertRequestOptionsSent(json payload) returns error? {
    decimal topP = check (check payload.top_p).cloneWithType();
    test:assertEquals(topP, TEST_TOP_P, "'top_p' must be sent when 'topP' is configured");
    test:assertEquals(check payload.service_tier, "flex", "'service_tier' must be sent when configured");
    test:assertEquals(check payload.prompt_cache_key, TEST_PROMPT_CACHE_KEY,
            "'prompt_cache_key' must be sent when configured");
    test:assertEquals(check payload.prompt_cache_retention, "24h",
            "'prompt_cache_retention' must be sent when configured");
    test:assertEquals(check payload.prompt_cache_options, {ttl: "30m"},
            "'prompt_cache_options.ttl' must be sent when 'promptCacheTtl' is configured");
    test:assertEquals(check payload.safety_identifier, TEST_SAFETY_IDENTIFIER,
            "'safety_identifier' must be sent when configured");
}

# Asserts, from inside the mock service, that no request option is sent when none is configured, so the
# request body is unchanged for existing users.
#
# + payload - The request body received by the mock service
# + return - An error if the payload is not a JSON object
isolated function assertRequestOptionsOmitted(json payload) returns error? {
    map<json> body = check payload.ensureType();
    foreach string key in REQUEST_OPTION_KEYS {
        test:assertFalse(body.hasKey(key), string `'${key}' must not be sent when it is not configured`);
    }
}

// ===== Request payload: options sent on all four request paths =====

@test:Config
function testChatCompletionsChatSendsRequestOptions() returns ai:Error? {
    ai:ChatAssistantMessage result = check chatOptionsProvider->chat(
        {role: ai:USER, content: "TRIGGER_OPTIONS_SENT hello"});
    test:assertEquals(result.content, "This is a mock response for: TRIGGER_OPTIONS_SENT hello");
}

@test:Config
function testChatCompletionsGenerateSendsRequestOptions() returns ai:Error? {
    int result = check chatOptionsProvider->generate(`TRIGGER_GEN_OPTIONS_SENT rate this out of 10`);
    test:assertEquals(result, 7);
}

@test:Config
function testResponsesChatSendsRequestOptions() returns ai:Error? {
    ai:ChatAssistantMessage result = check responsesOptionsProvider->chat(
        {role: ai:USER, content: "TRIGGER_OPTIONS_SENT hello"});
    test:assertEquals(result.content, "This is a mock response for: TRIGGER_OPTIONS_SENT hello");
}

@test:Config
function testResponsesGenerateSendsRequestOptions() returns ai:Error? {
    int result = check responsesOptionsProvider->generate(`TRIGGER_GEN_OPTIONS_SENT rate this out of 10`);
    test:assertEquals(result, 7);
}

// ===== Request payload: nothing sent when nothing is configured =====

@test:Config
function testChatCompletionsChatOmitsUnsetRequestOptions() returns ai:Error? {
    ai:ChatAssistantMessage result = check provider->chat({role: ai:USER, content: "TRIGGER_OPTIONS_OMITTED hello"});
    test:assertEquals(result.content, "This is a mock response for: TRIGGER_OPTIONS_OMITTED hello");
}

@test:Config
function testChatCompletionsGenerateOmitsUnsetRequestOptions() returns ai:Error? {
    int result = check provider->generate(`TRIGGER_GEN_OPTIONS_OMITTED rate this out of 10`);
    test:assertEquals(result, 7);
}

@test:Config
function testResponsesChatOmitsUnsetRequestOptions() returns ai:Error? {
    ai:ChatAssistantMessage result = check responsesNoOptionsProvider->chat(
        {role: ai:USER, content: "TRIGGER_OPTIONS_OMITTED hello"});
    test:assertEquals(result.content, "This is a mock response for: TRIGGER_OPTIONS_OMITTED hello");
}

@test:Config
function testResponsesGenerateOmitsUnsetRequestOptions() returns ai:Error? {
    int result = check responsesNoOptionsProvider->generate(`TRIGGER_GEN_OPTIONS_OMITTED rate this out of 10`);
    test:assertEquals(result, 7);
}

// ===== Validation =====

@test:Config
function testBuildRequestOptionsAcceptsBoundaryValues() returns ai:Error? {
    RequestOptions lower = check buildRequestOptions(0, (), (), (), (), ());
    test:assertEquals(lower.topP, 0d);
    RequestOptions upper = check buildRequestOptions(1, (), (), (), (), ());
    test:assertEquals(upper.topP, 1d);
    string maxLengthId = string:'join("", ...from int _ in 0 ..< 128 select "a");
    RequestOptions withId = check buildRequestOptions((), (), (), (), (), maxLengthId);
    test:assertEquals(withId.safetyIdentifier, maxLengthId);
}

@test:Config
function testBuildRequestOptionsWithNothingConfigured() returns ai:Error? {
    RequestOptions options = check buildRequestOptions((), (), (), (), (), ());
    test:assertEquals(options, {topP: (), serviceTier: (), promptCacheKey: (), promptCacheRetention: (),
        promptCacheTtl: (), safetyIdentifier: ()});
}

@test:Config
function testBuildRequestOptionsRejectsOutOfRangeTopP() {
    foreach decimal topP in <decimal[]>[-0.1, 1.1] {
        RequestOptions|ai:Error result = buildRequestOptions(topP, (), (), (), (), ());
        if result !is ai:Error {
            test:assertFail(string `Expected an error for topP = ${topP}`);
        }
        test:assertEquals(result.message(), string `'topP' must be between 0 and 1, found: ${topP}`);
    }
}

@test:Config
function testBuildRequestOptionsRejectsBlankPromptCacheKey() {
    foreach string key in ["", "   "] {
        RequestOptions|ai:Error result = buildRequestOptions((), (), key, (), (), ());
        if result !is ai:Error {
            test:assertFail(string `Expected an error for promptCacheKey = '${key}'`);
        }
        test:assertEquals(result.message(), "'promptCacheKey' must not be empty or blank");
    }
}

@test:Config
function testBuildRequestOptionsRejectsInvalidSafetyIdentifier() {
    string tooLong = string:'join("", ...from int _ in 0 ..< 129 select "a");
    foreach string id in ["", "  ", tooLong] {
        RequestOptions|ai:Error result = buildRequestOptions((), (), (), (), (), id);
        if result !is ai:Error {
            test:assertFail(string `Expected an error for safetyIdentifier of length ${id.length()}`);
        }
        test:assertTrue(result.message().startsWith("'safetyIdentifier' must be between 1 and 128 characters"),
                result.message());
    }
}

@test:Config
function testInitFailsForInvalidRequestOptions() {
    ModelProvider|ai:Error topPResult = new (API_KEY, GPT_4_1, SERVICE_URL, topP = 2);
    if topPResult !is ai:Error {
        test:assertFail("Expected initialization to fail for an out-of-range topP");
    }
    test:assertTrue(topPResult.message().includes("'topP' must be between 0 and 1"), topPResult.message());

    ModelProvider|ai:Error keyResult = new (API_KEY, GPT_4_1, SERVICE_URL, apiType = RESPONSES,
        promptCacheKey = "");
    if keyResult !is ai:Error {
        test:assertFail("Expected initialization to fail for an empty promptCacheKey");
    }
    test:assertEquals(keyResult.message(), "'promptCacheKey' must not be empty or blank");
}

// ===== Apply helpers =====

@test:Config
function testApplyChatCompletionsOptions() {
    RequestOptions options = {topP: TEST_TOP_P, serviceTier: PRIORITY, promptCacheKey: TEST_PROMPT_CACHE_KEY,
        promptCacheRetention: IN_MEMORY, promptCacheTtl: THIRTY_MINUTES, safetyIdentifier: TEST_SAFETY_IDENTIFIER};
    chat:CreateChatCompletionRequest request = {model: GPT_4_1, messages: []};
    applyChatCompletionsOptions(request, options);
    test:assertEquals(request?.top_p, TEST_TOP_P);
    test:assertEquals(request?.service_tier, "priority");
    test:assertEquals(request?.prompt_cache_key, TEST_PROMPT_CACHE_KEY);
    test:assertEquals(request?.prompt_cache_retention, "in_memory");
    test:assertEquals(request["prompt_cache_options"], {ttl: "30m"});
    test:assertEquals(request?.safety_identifier, TEST_SAFETY_IDENTIFIER);
}

@test:Config
function testApplyChatCompletionsOptionsLeavesUnsetFieldsOut() returns error? {
    chat:CreateChatCompletionRequest request = {model: GPT_4_1, messages: []};
    applyChatCompletionsOptions(request, {promptCacheKey: TEST_PROMPT_CACHE_KEY});
    map<json> body = check request.toJson().ensureType();
    test:assertEquals(body["prompt_cache_key"], TEST_PROMPT_CACHE_KEY);
    foreach string key in ["top_p", "service_tier", "prompt_cache_retention", "prompt_cache_options",
            "safety_identifier"] {
        test:assertFalse(body.hasKey(key), string `'${key}' must not be set when it is not configured`);
    }
}

@test:Config
function testApplyResponsesOptions() {
    RequestOptions options = {topP: TEST_TOP_P, serviceTier: DEFAULT, promptCacheKey: TEST_PROMPT_CACHE_KEY,
        promptCacheRetention: EXTENDED, promptCacheTtl: TWELVE_HOURS, safetyIdentifier: TEST_SAFETY_IDENTIFIER};
    responses:CreateResponse request = {model: GPT_4_1};
    applyResponsesOptions(request, options);
    test:assertEquals(request?.top_p, TEST_TOP_P);
    test:assertEquals(request?.service_tier, "default");
    test:assertEquals(request?.prompt_cache_key, TEST_PROMPT_CACHE_KEY);
    test:assertEquals(request?.prompt_cache_retention, "24h");
    test:assertEquals(request["prompt_cache_options"], {ttl: "12h"});
    test:assertEquals(request?.safety_identifier, TEST_SAFETY_IDENTIFIER);
}

@test:Config
function testApplyResponsesOptionsLeavesUnsetFieldsOut() returns error? {
    responses:CreateResponse request = {model: GPT_4_1};
    applyResponsesOptions(request, {});
    map<json> body = check request.toJson().ensureType();
    foreach string key in REQUEST_OPTION_KEYS {
        test:assertFalse(body.hasKey(key), string `'${key}' must not be set when it is not configured`);
    }
}

@test:Config
function testApplyOptionsSendsEveryEnumValue() {
    [ServiceTier, string][] serviceTiers = [[AUTO, "auto"], [DEFAULT, "default"], [FLEX, "flex"],
        [SCALE, "scale"], [PRIORITY, "priority"]];
    foreach [ServiceTier, string] [tier, wireValue] in serviceTiers {
        chat:CreateChatCompletionRequest chatRequest = {model: GPT_4_1, messages: []};
        applyChatCompletionsOptions(chatRequest, {serviceTier: tier});
        test:assertEquals(chatRequest?.service_tier, wireValue);
        responses:CreateResponse responsesRequest = {model: GPT_4_1};
        applyResponsesOptions(responsesRequest, {serviceTier: tier});
        test:assertEquals(responsesRequest?.service_tier, wireValue);
    }
    [PromptCacheRetention, string][] retentions = [[IN_MEMORY, "in_memory"], [EXTENDED, "24h"]];
    foreach [PromptCacheRetention, string] [retention, wireValue] in retentions {
        chat:CreateChatCompletionRequest chatRequest = {model: GPT_4_1, messages: []};
        applyChatCompletionsOptions(chatRequest, {promptCacheRetention: retention});
        test:assertEquals(chatRequest?.prompt_cache_retention, wireValue);
        responses:CreateResponse responsesRequest = {model: GPT_4_1};
        applyResponsesOptions(responsesRequest, {promptCacheRetention: retention});
        test:assertEquals(responsesRequest?.prompt_cache_retention, wireValue);
    }
    [PromptCacheTtl, string][] ttls = [[THIRTY_MINUTES, "30m"], [TWELVE_HOURS, "12h"]];
    foreach [PromptCacheTtl, string] [ttl, wireValue] in ttls {
        chat:CreateChatCompletionRequest chatRequest = {model: GPT_4_1, messages: []};
        applyChatCompletionsOptions(chatRequest, {promptCacheTtl: ttl});
        test:assertEquals(chatRequest["prompt_cache_options"], {ttl: wireValue});
        responses:CreateResponse responsesRequest = {model: GPT_4_1};
        applyResponsesOptions(responsesRequest, {promptCacheTtl: ttl});
        test:assertEquals(responsesRequest["prompt_cache_options"], {ttl: wireValue});
    }
}

// ===== Backward compatibility =====

@test:Config
function testPositionalInitIsUnchanged() returns ai:Error? {
    // Callers written against 1.5.0 pass up to `apiType` positionally; they must compile and send no new fields.
    ModelProvider chatProvider = check new (API_KEY, GPT_4_1, SERVICE_URL, 1000, 0.5, (), CHAT_COMPLETIONS);
    ai:ChatAssistantMessage chatResult = check chatProvider->chat(
        {role: ai:USER, content: "TRIGGER_OPTIONS_OMITTED positional"});
    test:assertEquals(chatResult.content, "This is a mock response for: TRIGGER_OPTIONS_OMITTED positional");

    ModelProvider responsesPositional = check new (API_KEY, GPT_4_1, SERVICE_URL, 1000, 0.5, (), RESPONSES);
    ai:ChatAssistantMessage responsesResult = check responsesPositional->chat(
        {role: ai:USER, content: "TRIGGER_OPTIONS_OMITTED positional"});
    test:assertEquals(responsesResult.content, "This is a mock response for: TRIGGER_OPTIONS_OMITTED positional");
}
