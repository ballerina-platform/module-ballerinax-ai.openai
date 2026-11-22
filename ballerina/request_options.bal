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
import ballerinax/openai.chat;
import ballerinax/openai.responses;

# The maximum length OpenAI accepts for `safety_identifier`.
const MAX_SAFETY_IDENTIFIER_LENGTH = 128;

# The request field that carries the prompt-cache lifetime for `gpt-5.6` and later models.
const PROMPT_CACHE_OPTIONS_FIELD = "prompt_cache_options";

# Optional request settings configured on the provider and sent with every request.
#
# They are kept in one immutable record, rather than as individual provider fields, so that the
# `generate()` bridge passes a single value and a new setting only needs to be added here and in the
# `apply*Options` functions. A field left as `()` is omitted from the request.
#
# + topP - Nucleus sampling (`top_p`)
# + serviceTier - The processing tier (`service_tier`)
# + promptCacheKey - The prompt-cache bucketing key (`prompt_cache_key`)
# + promptCacheRetention - The prompt-cache retention policy for models before `gpt-5.6` (`prompt_cache_retention`)
# + promptCacheTtl - The prompt-cache lifetime for `gpt-5.6` and later models (`prompt_cache_options.ttl`)
# + safetyIdentifier - The end-user identifier used for abuse detection (`safety_identifier`)
type RequestOptions readonly & record {|
    decimal? topP = ();
    ServiceTier? serviceTier = ();
    string? promptCacheKey = ();
    PromptCacheRetention? promptCacheRetention = ();
    PromptCacheTtl? promptCacheTtl = ();
    string? safetyIdentifier = ();
|};

# Validates the optional request settings and bundles them into a `RequestOptions` value, so that an
# invalid value fails at initialization instead of being rejected by OpenAI at the first call.
#
# Model-specific support (for example, extended prompt-cache retention or the flex tier) is not checked
# here: OpenAI changes those lists often, so the request is sent and OpenAI's error is returned instead.
#
# + topP - Nucleus sampling value, if configured
# + serviceTier - The service tier, if configured
# + promptCacheKey - The prompt-cache key, if configured
# + promptCacheRetention - The prompt-cache retention, if configured
# + promptCacheTtl - The prompt-cache lifetime, if configured
# + safetyIdentifier - The safety identifier, if configured
# + return - The validated options, or an `ai:Error` if a value is out of range
isolated function buildRequestOptions(decimal? topP, ServiceTier? serviceTier, string? promptCacheKey,
        PromptCacheRetention? promptCacheRetention, PromptCacheTtl? promptCacheTtl, string? safetyIdentifier)
        returns RequestOptions|ai:Error {
    if topP is decimal && (topP < 0d || topP > 1d) {
        return error ai:Error(string `'topP' must be between 0 and 1, found: ${topP}`);
    }
    if promptCacheKey is string && promptCacheKey.trim().length() == 0 {
        return error ai:Error("'promptCacheKey' must not be empty or blank");
    }
    if safetyIdentifier is string
            && (safetyIdentifier.trim().length() == 0 || safetyIdentifier.length() > MAX_SAFETY_IDENTIFIER_LENGTH) {
        return error ai:Error(string `'safetyIdentifier' must be between 1 and ${
                MAX_SAFETY_IDENTIFIER_LENGTH} characters, found: ${safetyIdentifier.length()}`);
    }
    return {topP, serviceTier, promptCacheKey, promptCacheRetention, promptCacheTtl, safetyIdentifier};
}

# Applies the configured request settings to a Chat Completions request. Unset settings are left out
# of the request, so the payload is unchanged when nothing is configured.
#
# + request - The request to update in place
# + options - The configured request settings
isolated function applyChatCompletionsOptions(chat:CreateChatCompletionRequest request, RequestOptions options) {
    decimal? topP = options.topP;
    if topP is decimal {
        request.top_p = topP;
    }
    ServiceTier? serviceTier = options.serviceTier;
    if serviceTier is ServiceTier {
        request.service_tier = serviceTier;
    }
    string? promptCacheKey = options.promptCacheKey;
    if promptCacheKey is string {
        request.prompt_cache_key = promptCacheKey;
    }
    PromptCacheRetention? promptCacheRetention = options.promptCacheRetention;
    if promptCacheRetention is PromptCacheRetention {
        request.prompt_cache_retention = promptCacheRetention;
    }
    PromptCacheTtl? promptCacheTtl = options.promptCacheTtl;
    if promptCacheTtl is PromptCacheTtl {
        // The connector does not model `prompt_cache_options` yet, so it is sent as an extra field of the
        // open request record.
        request[PROMPT_CACHE_OPTIONS_FIELD] = {ttl: promptCacheTtl};
    }
    string? safetyIdentifier = options.safetyIdentifier;
    if safetyIdentifier is string {
        request.safety_identifier = safetyIdentifier;
    }
}

# Applies the configured request settings to a Responses API request. Unset settings are left out
# of the request, so the payload is unchanged when nothing is configured.
#
# + request - The request to update in place
# + options - The configured request settings
isolated function applyResponsesOptions(responses:CreateResponse request, RequestOptions options) {
    decimal? topP = options.topP;
    if topP is decimal {
        request.top_p = topP;
    }
    ServiceTier? serviceTier = options.serviceTier;
    if serviceTier is ServiceTier {
        request.service_tier = serviceTier;
    }
    string? promptCacheKey = options.promptCacheKey;
    if promptCacheKey is string {
        request.prompt_cache_key = promptCacheKey;
    }
    PromptCacheRetention? promptCacheRetention = options.promptCacheRetention;
    if promptCacheRetention is PromptCacheRetention {
        request.prompt_cache_retention = promptCacheRetention;
    }
    PromptCacheTtl? promptCacheTtl = options.promptCacheTtl;
    if promptCacheTtl is PromptCacheTtl {
        // The connector does not model `prompt_cache_options` yet, so it is sent as an extra field of the
        // open request record.
        request[PROMPT_CACHE_OPTIONS_FIELD] = {ttl: promptCacheTtl};
    }
    string? safetyIdentifier = options.safetyIdentifier;
    if safetyIdentifier is string {
        request.safety_identifier = safetyIdentifier;
    }
}
