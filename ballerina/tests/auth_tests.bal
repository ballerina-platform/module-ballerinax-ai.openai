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
import ballerina/http;
import ballerina/lang.runtime;
import ballerina/test;
import ballerinax/openai.chat;
import ballerinax/openai.embeddings;
import ballerinax/openai.responses;

const AUTH_SERVICE_URL = "http://localhost:8091/auth";
const TOKEN_SERVICE_URL = "http://localhost:8091/auth/oauth";
const AUTH_API_KEY = "sk-test-key";
const ORGANIZATION_ID = "org-test";
const PROJECT_ID = "proj_test";
const IDENTITY_PROVIDER_ID = "idp_test";
const SERVICE_ACCOUNT_ID = "svc_acct_test";
const IDENTITY_TOKEN = "eyJ.test-identity-token.sig";
const AUTH_HEADERS = ["authorization", "openai-organization", "openai-project"];

// The headers received by the mock API, keyed by `<test ID>:<call>:<header>`.
isolated map<json> capturedAuthHeaders = {};
// The token exchange requests received by the mock token endpoint, keyed by test ID.
isolated map<map<json>[]> tokenExchangeRequests = {};

isolated function captureAuthHeaders(string testId, string call, http:Request req) {
    foreach string header in AUTH_HEADERS {
        string|http:HeaderNotFoundError value = req.getHeader(header);
        lock {
            capturedAuthHeaders[string `${testId}:${call}:${header}`] = value is string ? value : ();
        }
    }
}

isolated function getAuthHeader(string testId, string call, string header) returns string?|error {
    json value;
    lock {
        if !capturedAuthHeaders.hasKey(string `${testId}:${call}:${header}`) {
            return error(string `No ${call} request was received for ${testId}`);
        }
        value = capturedAuthHeaders[string `${testId}:${call}:${header}`].clone();
    }
    return value.ensureType();
}

// The fake clocks of the timing tests, in seconds, keyed by test ID.
isolated map<decimal> fakeTimes = {};

isolated function fakeNow(string testId) returns decimal {
    lock {
        return fakeTimes[testId] ?: 0;
    }
}

isolated function advanceFakeClock(string testId, decimal seconds) {
    lock {
        fakeTimes[testId] = (fakeTimes[testId] ?: 0) + seconds;
    }
}

isolated function getTokenExchangeRequests(string testId) returns map<json>[] {
    lock {
        return (tokenExchangeRequests[testId] ?: []).clone();
    }
}

service /auth on new http:Listener(8091) {
    resource function post [string testId]/chat/completions(http:Request req, @http:Payload json payload)
            returns chat:CreateChatCompletionResponse|stream<http:SseEvent, error?> {
        if payload.'stream == true {
            captureAuthHeaders(testId, "stream", req);
            return sseEvents([chatChunk(string `{"role":"assistant","content":"Hi"}`), chatChunkWithFinishReason("stop"), "[DONE]"]);
        }
        boolean isGenerate = payload.tools is json[];
        captureAuthHeaders(testId, isGenerate ? "generate" : "chat", req);
        return isGenerate ? getGenerateResultToolResponse("{\"result\": 5}")
            : getChatCompletionsSimpleChatResponse("Hi");
    }

    resource function post [string testId]/responses(http:Request req, @http:Payload json payload)
            returns responses:Response|stream<http:SseEvent, error?> {
        if payload.'stream == true {
            captureAuthHeaders(testId, "stream", req);
            return sseEvents([string `{"type":"response.output_text.delta","output_index":0,"delta":"Hi"}`, responsesCompleted()]);
        }
        boolean isGenerate = payload.tools is json[];
        captureAuthHeaders(testId, isGenerate ? "generate" : "chat", req);
        return isGenerate ? getResponsesGenerateResultResponse("{\"result\": 5}")
            : getTestResponsesApiChatResponse("Hi");
    }

    resource function post [string testId]/embeddings(http:Request req, @http:Payload json payload)
            returns embeddings:CreateEmbeddingResponse|error {
        json input = check payload.input;
        int count = input is json[] ? input.length() : 1;
        captureAuthHeaders(testId, input is json[] ? "batchEmbed" : "embed", req);
        embeddings:CreateEmbeddingResponse_data[] data = [];
        foreach int i in 0 ..< count {
            data.push({index: i, 'object: "embedding", embedding: [0.1, 0.2, 0.3]});
        }
        return {'object: "list", model: TEXT_EMBEDDING_3_SMALL, data, usage: {prompt_tokens: 5, total_tokens: 5}};
    }

    // Mock token exchange endpoint. Issues access tokens that expire in `expiresIn` seconds. With `failAfter` > 0,
    // exchanges after the first `failAfter` fail; with -1, every exchange fails. With `failDelay`, a failing
    // exchange responds after that many seconds. With `clockAdvance`, a failing exchange moves the fake clock of the
    // test forward by that many seconds, as if it took that long. A failing exchange returns a 401, or a 503 with
    // `unavailable`.
    resource function post oauth/[string testId]/[int expiresIn]/[int failAfter]/token(
            @http:Payload map<json> payload, decimal? failDelay, decimal? clockAdvance, boolean unavailable = false)
            returns json|http:Unauthorized|http:ServiceUnavailable {
        int count;
        lock {
            map<json>[] requests = tokenExchangeRequests[testId] ?: [];
            requests.push(payload.clone());
            tokenExchangeRequests[testId] = requests;
            count = requests.length();
        }
        if failAfter == -1 || (failAfter > 0 && count > failAfter) {
            if failDelay is decimal {
                runtime:sleep(failDelay);
            }
            if clockAdvance is decimal {
                advanceFakeClock(testId, clockAdvance);
            }
            if unavailable {
                return <http:ServiceUnavailable>{body: {'error: "temporarily_unavailable"}};
            }
            return <http:Unauthorized>{body: {'error: "invalid_grant", error_description: "Token exchange denied"}};
        }
        return {
            access_token: string `wif-access-token-${testId}-${count}`,
            issued_token_type: "urn:ietf:params:oauth:token-type:access_token",
            token_type: "Bearer",
            expires_in: expiresIn,
            expires_at: 1789045200
        };
    }
}

function authServiceUrl(string testId) returns string => string `${AUTH_SERVICE_URL}/${testId}`;

function tokenUrl(string testId, int expiresIn = 3600, int failAfter = 0, decimal? failDelay = (),
        boolean unavailable = false, decimal? clockAdvance = ()) returns string {
    string url = string `${TOKEN_SERVICE_URL}/${testId}/${expiresIn}/${failAfter}/token?unavailable=${unavailable}`;
    if failDelay is decimal {
        url += string `&failDelay=${failDelay}`;
    }
    if clockAdvance is decimal {
        url += string `&clockAdvance=${clockAdvance}`;
    }
    return url;
}

function workloadIdentityConfig(string testId, int expiresIn = 3600, int failAfter = 0,
        SubjectTokenType identityTokenType = JWT, decimal? failDelay = (), boolean unavailable = false)
        returns WorkloadIdentityConfig => {
    identityProviderId: IDENTITY_PROVIDER_ID,
    serviceAccountId: SERVICE_ACCOUNT_ID,
    identityToken: IDENTITY_TOKEN,
    identityTokenType,
    tokenUrl: tokenUrl(testId, expiresIn, failAfter, failDelay, unavailable)
};

function chatConcurrently(ModelProvider provider, int count) returns (ai:ChatAssistantMessage|ai:Error)[] {
    future<ai:ChatAssistantMessage|ai:Error>[] calls = [];
    foreach int i in 0 ..< count {
        future<ai:ChatAssistantMessage|ai:Error> call = start provider->chat([{role: ai:USER, content: "Hi"}]);
        calls.push(call);
    }
    (ai:ChatAssistantMessage|ai:Error)[] results = [];
    foreach future<ai:ChatAssistantMessage|ai:Error> call in calls {
        ai:ChatAssistantMessage|ai:Error result = wait call;
        results.push(result);
    }
    return results;
}

function callChatAndGenerate(ModelProvider provider) returns error? {
    _ = check provider->chat([{role: ai:USER, content: "Hi"}]);
    int result = check provider->generate(`Pick a number`);
    test:assertEquals(result, 5);
}

function assertAuthHeaders(string testId, string[] calls, string authorization, string? organization = (),
        string? project = ()) returns error? {
    foreach string call in calls {
        test:assertEquals(check getAuthHeader(testId, call, "authorization"), authorization,
            string `Unexpected Authorization header on ${call}`);
        test:assertEquals(check getAuthHeader(testId, call, "openai-organization"), organization,
            string `Unexpected OpenAI-Organization header on ${call}`);
        test:assertEquals(check getAuthHeader(testId, call, "openai-project"), project,
            string `Unexpected OpenAI-Project header on ${call}`);
    }
}

function assertTokenExchangeRequest(map<json> request, SubjectTokenType identityTokenType = JWT) {
    test:assertEquals(request, {
        grant_type: "urn:ietf:params:oauth:grant-type:token-exchange",
        subject_token: IDENTITY_TOKEN,
        subject_token_type: identityTokenType,
        identity_provider_id: IDENTITY_PROVIDER_ID,
        service_account_id: SERVICE_ACCOUNT_ID
    });
}

// ---------------------------------------------------------------------------------------------------------------
// API keys and bearer tokens
// ---------------------------------------------------------------------------------------------------------------

@test:Config
function testStringApiKeyAuth() returns error? {
    string testId = "string-api-key";
    check callChatAndGenerate(check new (AUTH_API_KEY, GPT_4_1, authServiceUrl(testId)));
    check assertAuthHeaders(testId, ["chat", "generate"], string `Bearer ${AUTH_API_KEY}`);
}

@test:Config
function testStringApiKeyAuthAsNamedArgumentWithResponsesApi() returns error? {
    string testId = "string-api-key-responses";
    check callChatAndGenerate(check new (apiKey = AUTH_API_KEY, modelType = GPT_4O,
        serviceUrl = authServiceUrl(testId), apiType = RESPONSES));
    check assertAuthHeaders(testId, ["chat", "generate"], string `Bearer ${AUTH_API_KEY}`);
}

@test:Config
function testApiKeyConfigAuth() returns error? {
    string testId = "api-key-config";
    check callChatAndGenerate(check new ({apiKey: AUTH_API_KEY}, GPT_4_1, authServiceUrl(testId)));
    check assertAuthHeaders(testId, ["chat", "generate"], string `Bearer ${AUTH_API_KEY}`);
}

@test:Config
function testApiKeyConfigWithOrganizationAndProject() returns error? {
    string testId = "api-key-org-project";
    check callChatAndGenerate(check new ({apiKey: AUTH_API_KEY, organization: ORGANIZATION_ID, project: PROJECT_ID},
        GPT_4_1, authServiceUrl(testId)));
    check assertAuthHeaders(testId, ["chat", "generate"], string `Bearer ${AUTH_API_KEY}`, ORGANIZATION_ID,
        PROJECT_ID);
}

@test:Config
function testApiKeyConfigWithProjectOnlyWithResponsesApi() returns error? {
    string testId = "api-key-project-responses";
    check callChatAndGenerate(check new ({apiKey: AUTH_API_KEY, project: PROJECT_ID}, GPT_4O,
        authServiceUrl(testId), apiType = RESPONSES));
    check assertAuthHeaders(testId, ["chat", "generate"], string `Bearer ${AUTH_API_KEY}`, project = PROJECT_ID);
}

@test:Config
function testBearerTokenAuth() returns error? {
    string testId = "bearer-token";
    check callChatAndGenerate(check new ({token: "access-token-from-elsewhere"}, GPT_4_1, authServiceUrl(testId)));
    check assertAuthHeaders(testId, ["chat", "generate"], "Bearer access-token-from-elsewhere");
}

@test:Config
function testBearerTokenIsTrimmed() returns error? {
    string testId = "bearer-token-trimmed";
    ModelProvider provider = check new ({token: string ` access-token-from-elsewhere${"\n"}`}, GPT_4_1,
        authServiceUrl(testId));
    _ = check provider->chat([{role: ai:USER, content: "Hi"}]);
    check assertAuthHeaders(testId, ["chat"], "Bearer access-token-from-elsewhere");
}

@test:Config
function testEmptyBearerTokenFails() {
    foreach string token in ["", " \n"] {
        ModelProvider|ai:Error provider = new ({token}, GPT_4_1);
        if provider !is ai:Error {
            test:assertFail("Expected an ai:Error for an empty access token");
        }
        test:assertEquals(provider.message(), "The OpenAI access token is empty");
        EmbeddingProvider|ai:Error embeddingProvider = new ({token}, TEXT_EMBEDDING_3_SMALL);
        if embeddingProvider !is ai:Error {
            test:assertFail("Expected an ai:Error for an empty access token");
        }
        test:assertEquals(embeddingProvider.message(), "The OpenAI access token is empty");
    }
}

@test:Config
function testBlankOrganizationAndProjectAreNotSent() returns error? {
    // A common pattern is `configurable string organization = "";`, which must not send an empty header.
    string testId = "blank-organization-project";
    ModelProvider provider = check new ({apiKey: AUTH_API_KEY, organization: "", project: " "}, GPT_4_1,
        authServiceUrl(testId));
    check callChatAndGenerate(provider);
    check assertAuthHeaders(testId, ["chat", "generate"], string `Bearer ${AUTH_API_KEY}`);
    EmbeddingProvider embeddingProvider = check new ({apiKey: AUTH_API_KEY, organization: " ", project: ""},
        TEXT_EMBEDDING_3_SMALL, authServiceUrl(testId));
    _ = check embeddingProvider->embed(<ai:TextChunk>{content: "Hello"});
    check assertAuthHeaders(testId, ["embed"], string `Bearer ${AUTH_API_KEY}`);
    // Surrounding spaces are trimmed.
    string trimmedId = "trimmed-organization-project";
    ModelProvider trimmedProvider = check new ({apiKey: AUTH_API_KEY, organization: string ` ${ORGANIZATION_ID} `,
        project: string `${PROJECT_ID}${"\n"}`}, GPT_4_1, authServiceUrl(trimmedId));
    _ = check trimmedProvider->chat([{role: ai:USER, content: "Hi"}]);
    check assertAuthHeaders(trimmedId, ["chat"], string `Bearer ${AUTH_API_KEY}`, ORGANIZATION_ID, PROJECT_ID);
}

@test:Config
function testApiKeyIsTrimmed() returns error? {
    string testId = "api-key-trimmed";
    // A key read from a file or an environment variable may end with a newline.
    ModelProvider stringProvider = check new (string ` ${AUTH_API_KEY}${"\n"}`, GPT_4_1, authServiceUrl(testId));
    _ = check stringProvider->chat([{role: ai:USER, content: "Hi"}]);
    check assertAuthHeaders(testId, ["chat"], string `Bearer ${AUTH_API_KEY}`);
    ModelProvider configProvider = check new ({apiKey: string `${AUTH_API_KEY}${"\n"}`, project: PROJECT_ID},
        GPT_4_1, authServiceUrl(testId));
    _ = check configProvider->chat([{role: ai:USER, content: "Hi"}]);
    check assertAuthHeaders(testId, ["chat"], string `Bearer ${AUTH_API_KEY}`, project = PROJECT_ID);
}

@test:Config
function testEmptyApiKeyFails() {
    foreach string|ApiKeyConfig apiKey in ["", " \n", {apiKey: ""}] {
        ModelProvider|ai:Error provider = new (apiKey, GPT_4_1);
        if provider !is ai:Error {
            test:assertFail("Expected an ai:Error for an empty API key");
        }
        test:assertEquals(provider.message(), "The OpenAI API key is empty");
        EmbeddingProvider|ai:Error embeddingProvider = new (apiKey, TEXT_EMBEDDING_3_SMALL);
        if embeddingProvider !is ai:Error {
            test:assertFail("Expected an ai:Error for an empty API key");
        }
        test:assertEquals(embeddingProvider.message(), "The OpenAI API key is empty");
    }
}

@test:Config
function testAuthConfigType() returns error? {
    // `AuthConfig` is public, so callers can keep the authentication configuration in their own variables, and it
    // is `anydata`, so it can be `configurable`.
    AuthConfig[] configs = [AUTH_API_KEY, {apiKey: AUTH_API_KEY}, {token: "access-token"},
        workloadIdentityConfig("wif-auth-config-type")];
    foreach AuthConfig config in configs {
        test:assertTrue(config is anydata);
        ModelProvider _ = check new (config, GPT_4_1, authServiceUrl("auth-config-type"));
    }
}

@test:Config
function testEmbeddingProviderStringApiKeyAuth() returns error? {
    string testId = "embeddings-string-api-key";
    EmbeddingProvider provider = check new (AUTH_API_KEY, TEXT_EMBEDDING_3_SMALL, authServiceUrl(testId));
    _ = check provider->embed(<ai:TextChunk>{content: "Hello"});
    _ = check provider->batchEmbed([<ai:TextChunk>{content: "Hello"}, <ai:TextChunk>{content: "World"}]);
    check assertAuthHeaders(testId, ["embed", "batchEmbed"], string `Bearer ${AUTH_API_KEY}`);
}

@test:Config
function testEmbeddingProviderApiKeyConfigWithOrganizationAndProject() returns error? {
    string testId = "embeddings-org-project";
    EmbeddingProvider provider = check new ({apiKey: AUTH_API_KEY, organization: ORGANIZATION_ID,
        project: PROJECT_ID}, TEXT_EMBEDDING_3_SMALL, authServiceUrl(testId));
    _ = check provider->embed(<ai:TextChunk>{content: "Hello"});
    _ = check provider->batchEmbed([<ai:TextChunk>{content: "Hello"}, <ai:TextChunk>{content: "World"}]);
    check assertAuthHeaders(testId, ["embed", "batchEmbed"], string `Bearer ${AUTH_API_KEY}`, ORGANIZATION_ID,
        PROJECT_ID);
}

// ---------------------------------------------------------------------------------------------------------------
// Workload Identity Federation
// ---------------------------------------------------------------------------------------------------------------

@test:Config
function testWorkloadIdentityAuth() returns error? {
    string testId = "wif-chat-completions";
    check callChatAndGenerate(check new (workloadIdentityConfig(testId), GPT_4_1, authServiceUrl(testId)));
    // One exchange; the access token is reused for the second request.
    map<json>[] requests = getTokenExchangeRequests(testId);
    test:assertEquals(requests.length(), 1);
    assertTokenExchangeRequest(requests[0]);
    check assertAuthHeaders(testId, ["chat", "generate"], string `Bearer wif-access-token-${testId}-1`);
}

@test:Config
function testWorkloadIdentityAuthWithResponsesApiAndIdToken() returns error? {
    string testId = "wif-responses";
    check callChatAndGenerate(check new (workloadIdentityConfig(testId, identityTokenType = ID_TOKEN), GPT_4O,
        authServiceUrl(testId), apiType = RESPONSES));
    map<json>[] requests = getTokenExchangeRequests(testId);
    test:assertEquals(requests.length(), 1);
    assertTokenExchangeRequest(requests[0], ID_TOKEN);
    check assertAuthHeaders(testId, ["chat", "generate"], string `Bearer wif-access-token-${testId}-1`);
}

@test:Config
function testWorkloadIdentityAuthWithEmbeddingProvider() returns error? {
    string testId = "wif-embeddings";
    EmbeddingProvider provider = check new (workloadIdentityConfig(testId), TEXT_EMBEDDING_3_SMALL,
        authServiceUrl(testId));
    _ = check provider->embed(<ai:TextChunk>{content: "Hello"});
    _ = check provider->batchEmbed([<ai:TextChunk>{content: "Hello"}, <ai:TextChunk>{content: "World"}]);
    test:assertEquals(getTokenExchangeRequests(testId).length(), 1);
    check assertAuthHeaders(testId, ["embed", "batchEmbed"], string `Bearer wif-access-token-${testId}-1`);
}

// `chat` and `chatAsStream` use the same access token: the identity token is exchanged once, not once per kind of
// request, and both requests carry the access token from that single exchange.
@test:Config
function testWorkloadIdentityStreamingSharesTheTokenExchange() returns error? {
    string testId = "wif-stream";
    ModelProvider provider = check new (workloadIdentityConfig(testId), GPT_4_1, authServiceUrl(testId));
    _ = check provider->chat([{role: ai:USER, content: "Hi"}]);
    stream<ai:ChatMessageChunk, ai:Error?> chunks = check provider->chatAsStream([{role: ai:USER, content: "Hi"}]);
    _ = check collectChunks(chunks);
    test:assertEquals(getTokenExchangeRequests(testId).length(), 1);
    check assertAuthHeaders(testId, ["chat", "stream"], string `Bearer wif-access-token-${testId}-1`);
}

@test:Config
function testWorkloadIdentityStreamingSharesTheTokenExchangeWithResponsesApi() returns error? {
    string testId = "wif-stream-responses";
    ModelProvider provider = check new (workloadIdentityConfig(testId), GPT_4O, authServiceUrl(testId),
        apiType = RESPONSES);
    _ = check provider->chat([{role: ai:USER, content: "Hi"}]);
    stream<ai:ChatMessageChunk, ai:Error?> chunks = check provider->chatAsStream([{role: ai:USER, content: "Hi"}]);
    _ = check collectChunks(chunks);
    test:assertEquals(getTokenExchangeRequests(testId).length(), 1);
    check assertAuthHeaders(testId, ["chat", "stream"], string `Bearer wif-access-token-${testId}-1`);
}

// A streaming-only caller still gets organization and project headers and a bearer token.
@test:Config
function testApiKeyConfigAuthIsSentOnStreamingRequests() returns error? {
    string testId = "api-key-config-stream";
    ModelProvider provider = check new ({apiKey: AUTH_API_KEY, organization: ORGANIZATION_ID, project: PROJECT_ID},
        GPT_4_1, authServiceUrl(testId));
    stream<ai:ChatMessageChunk, ai:Error?> chunks = check provider->chatAsStream([{role: ai:USER, content: "Hi"}]);
    _ = check collectChunks(chunks);
    check assertAuthHeaders(testId, ["stream"], string `Bearer ${AUTH_API_KEY}`, ORGANIZATION_ID, PROJECT_ID);
}

@test:Config
function testWorkloadIdentityConcurrentRequestsExchangeOnce() returns error? {
    string testId = "wif-concurrent";
    ModelProvider provider = check new (workloadIdentityConfig(testId), GPT_4_1, authServiceUrl(testId));
    foreach ai:ChatAssistantMessage|ai:Error result in chatConcurrently(provider, 10) {
        _ = check result;
    }
    test:assertEquals(getTokenExchangeRequests(testId).length(), 1);
}

@test:Config
function testWorkloadIdentityReusesShortLivedAccessToken() returns error? {
    string testId = "wif-short-lived";
    // A 100-second access token is inside the 120-second refresh buffer from the start. It is refreshed halfway
    // through its lifetime instead, so back-to-back requests share one exchange.
    ModelProvider provider = check new (workloadIdentityConfig(testId, expiresIn = 100), GPT_4_1,
        authServiceUrl(testId));
    check callChatAndGenerate(provider);
    test:assertEquals(getTokenExchangeRequests(testId).length(), 1);
}

// The timing tests below create a `WorkloadIdentityClientProvider` with a fake clock and move the clock forward, so
// they check when the access token is refreshed, reused and given up without waiting. They use the default timing
// settings: an access token that expires in 600 seconds is refreshed after 480 seconds, and is used until 570
// seconds if the refresh fails. After a temporary failure, the token endpoint is not called again for 5 seconds.

function workloadIdentityProvider(string testId, int expiresIn = 600, int failAfter = 0,
        decimal? clockAdvance = (), decimal? failDelay = (), boolean unavailable = false)
        returns WorkloadIdentityClientProvider|error {
    http:Client tokenClient = check new (tokenUrl(testId, expiresIn, failAfter, failDelay, unavailable,
        clockAdvance));
    Clock clock = isolated function() returns decimal => fakeNow(testId);
    final string serviceUrl = authServiceUrl(testId);
    ClientFactory clientFactory = isolated function(string token) returns ConnectorClient|ai:Error =>
        createChatClient(token, serviceUrl, {});
    return new (tokenClient, {
        subject_token_type: JWT,
        identity_provider_id: IDENTITY_PROVIDER_ID,
        service_account_id: SERVICE_ACCOUNT_ID
    }, IDENTITY_TOKEN, clientFactory, {clock});
}

// Sends a chat completion request with the provider's current client, and returns the `Authorization` header that
// the mock received.
function sendWithCurrentClient(string testId, WorkloadIdentityClientProvider provider) returns string?|error {
    chat:Client llmClient = check getChatClient(provider);
    _ = check llmClient->/chat/completions.post({model: GPT_4_1, messages: [{role: "user", content: "Hi"}]});
    return getAuthHeader(testId, "chat", "authorization");
}

function getClientsConcurrently(WorkloadIdentityClientProvider provider, int count)
        returns (ConnectorClient|ai:Error)[] {
    future<ConnectorClient|ai:Error>[] calls = [];
    foreach int i in 0 ..< count {
        future<ConnectorClient|ai:Error> call = start provider.getClient();
        calls.push(call);
    }
    (ConnectorClient|ai:Error)[] results = [];
    foreach future<ConnectorClient|ai:Error> call in calls {
        ConnectorClient|ai:Error result = wait call;
        results.push(result);
    }
    return results;
}

@test:Config
function testWorkloadIdentityRefreshesAccessTokenBeforeExpiry() returns error? {
    string testId = "wif-refresh";
    WorkloadIdentityClientProvider provider = check workloadIdentityProvider(testId);
    test:assertEquals(check sendWithCurrentClient(testId, provider), string `Bearer wif-access-token-${testId}-1`);
    ConnectorClient firstClient = check provider.getClient();
    advanceFakeClock(testId, 479);
    test:assertEquals(check sendWithCurrentClient(testId, provider), string `Bearer wif-access-token-${testId}-1`);
    test:assertTrue(check provider.getClient() === firstClient, "Expected the client to be reused");
    test:assertEquals(getTokenExchangeRequests(testId).length(), 1);
    // After the refresh, requests use a new client that sends the new access token.
    advanceFakeClock(testId, 2);
    test:assertEquals(check sendWithCurrentClient(testId, provider), string `Bearer wif-access-token-${testId}-2`);
    test:assertFalse(check provider.getClient() === firstClient, "Expected a new client after the refresh");
    test:assertEquals(getTokenExchangeRequests(testId).length(), 2);
}

@test:Config
function testWorkloadIdentityRebuildsConnectorClients() returns error? {
    // A 1-second access token is refreshed after half a second, so the requests after the sleep use new clients
    // that send the second access token, on every API and on the `generate()` path.
    string chatTestId = "wif-rebuild-chat";
    string responsesTestId = "wif-rebuild-responses";
    string embeddingsTestId = "wif-rebuild-embeddings";
    ModelProvider chatProvider = check new (workloadIdentityConfig(chatTestId, expiresIn = 1), GPT_4_1,
        authServiceUrl(chatTestId));
    ModelProvider responsesProvider = check new (workloadIdentityConfig(responsesTestId, expiresIn = 1), GPT_4_1,
        authServiceUrl(responsesTestId), apiType = RESPONSES);
    EmbeddingProvider embeddingProvider = check new (workloadIdentityConfig(embeddingsTestId, expiresIn = 1),
        TEXT_EMBEDDING_3_SMALL, authServiceUrl(embeddingsTestId));
    check callChatAndGenerate(chatProvider);
    check callChatAndGenerate(responsesProvider);
    _ = check embeddingProvider->embed(<ai:TextChunk>{content: "Hello"});
    check assertAuthHeaders(chatTestId, ["chat", "generate"], string `Bearer wif-access-token-${chatTestId}-1`);
    check assertAuthHeaders(responsesTestId, ["chat", "generate"],
        string `Bearer wif-access-token-${responsesTestId}-1`);
    check assertAuthHeaders(embeddingsTestId, ["embed"], string `Bearer wif-access-token-${embeddingsTestId}-1`);
    // Any time after half a second works, so the sleep does not need to be precise.
    runtime:sleep(1);
    int _ = check chatProvider->generate(`Pick a number`);
    _ = check chatProvider->chat([{role: ai:USER, content: "Hi"}]);
    int _ = check responsesProvider->generate(`Pick a number`);
    _ = check responsesProvider->chat([{role: ai:USER, content: "Hi"}]);
    _ = check embeddingProvider->batchEmbed([<ai:TextChunk>{content: "Hello"}, <ai:TextChunk>{content: "World"}]);
    check assertAuthHeaders(chatTestId, ["chat", "generate"], string `Bearer wif-access-token-${chatTestId}-2`);
    check assertAuthHeaders(responsesTestId, ["chat", "generate"],
        string `Bearer wif-access-token-${responsesTestId}-2`);
    check assertAuthHeaders(embeddingsTestId, ["batchEmbed"], string `Bearer wif-access-token-${embeddingsTestId}-2`);
    foreach string testId in [chatTestId, responsesTestId, embeddingsTestId] {
        test:assertEquals(getTokenExchangeRequests(testId).length(), 2);
    }
}

@test:Config
function testWorkloadIdentityRefreshesShortLivedAccessTokenHalfwayThrough() returns error? {
    string testId = "wif-refresh-short-lived";
    // A 100-second access token is inside the 120-second refresh buffer from the start, so it is refreshed
    // halfway through its lifetime instead.
    WorkloadIdentityClientProvider provider = check workloadIdentityProvider(testId, expiresIn = 100);
    _ = check provider.getClient();
    advanceFakeClock(testId, 49);
    test:assertEquals(check sendWithCurrentClient(testId, provider), string `Bearer wif-access-token-${testId}-1`);
    advanceFakeClock(testId, 2);
    test:assertEquals(check sendWithCurrentClient(testId, provider), string `Bearer wif-access-token-${testId}-2`);
}

@test:Config
function testWorkloadIdentityUsesCachedTokenWhenRefreshFails() returns error? {
    string testId = "wif-refresh-fails";
    // The first exchange succeeds and the rest fail. The cached access token is used until 570 seconds.
    WorkloadIdentityClientProvider provider = check workloadIdentityProvider(testId, failAfter = 1);
    _ = check provider.getClient();
    advanceFakeClock(testId, 481);
    // The client for the cached access token keeps being used.
    test:assertEquals(check sendWithCurrentClient(testId, provider), string `Bearer wif-access-token-${testId}-1`);
    test:assertEquals(getTokenExchangeRequests(testId).length(), 2);
    advanceFakeClock(testId, 90);
    ConnectorClient|ai:Error expired = provider.getClient();
    if expired !is ai:LlmError {
        test:assertFail("Expected an ai:LlmError once the cached access token is inside the expiry buffer");
    }
}

@test:Config
function testWorkloadIdentityRechecksExpiryAfterRefreshFails() returns error? {
    string testId = "wif-refresh-fails-slowly";
    // The refresh starts at 481 seconds and fails 100 seconds later, after the cached access token may be used,
    // so the cached access token must not be returned.
    WorkloadIdentityClientProvider provider = check workloadIdentityProvider(testId, failAfter = 1,
        clockAdvance = 100);
    _ = check provider.getClient();
    advanceFakeClock(testId, 481);
    ConnectorClient|ai:Error result = provider.getClient();
    if result !is ai:LlmError {
        test:assertFail("Expected an ai:LlmError once the access token is inside the expiry buffer");
    }
    test:assertEquals(getTokenExchangeRequests(testId).length(), 2);
}

@test:Config
function testWorkloadIdentityDoesNotRetryTokenExchange() returns error? {
    string testId = "wif-no-retry";
    // The retry configuration applies only to requests to the OpenAI API, not to the token exchange.
    ModelProvider provider = check new (workloadIdentityConfig(testId, failAfter = -1), GPT_4_1,
        authServiceUrl(testId), retryConfig = {count: 3, interval: 0.1, statusCodes: [401]});
    ai:ChatAssistantMessage|ai:Error result = provider->chat([{role: ai:USER, content: "Hi"}]);
    if result !is ai:LlmError {
        test:assertFail("Expected an ai:LlmError");
    }
    test:assertEquals(getTokenExchangeRequests(testId).length(), 1);
}

@test:Config
function testWorkloadIdentityStopsExchangingAfterRejection() returns error? {
    string testId = "wif-rejected";
    // A rejected identity token cannot succeed later, so concurrent and later requests return the same error
    // without calling the token endpoint again. The token endpoint takes 0.2 seconds to fail, so the concurrent
    // requests wait for the first exchange.
    WorkloadIdentityClientProvider provider = check workloadIdentityProvider(testId, failAfter = -1, failDelay = 0.2);
    foreach ConnectorClient|ai:Error result in getClientsConcurrently(provider, 10) {
        if result !is ai:LlmError {
            test:assertFail("Expected an ai:LlmError");
        }
        test:assertTrue(result.message().includes("Create a new provider with a new identity token"),
            result.message());
    }
    advanceFakeClock(testId, 3600);
    ConnectorClient|ai:Error later = provider.getClient();
    if later !is ai:LlmError {
        test:assertFail("Expected an ai:LlmError after the backoff period");
    }
    test:assertEquals(getTokenExchangeRequests(testId).length(), 1);
}

@test:Config
function testWorkloadIdentityBacksOffAfterFailedRefresh() returns error? {
    string testId = "wif-backoff";
    // The token endpoint is unavailable after the first exchange, a failure that may be temporary.
    WorkloadIdentityClientProvider provider = check workloadIdentityProvider(testId, failAfter = 1, unavailable = true);
    ConnectorClient firstClient = check provider.getClient();
    // At 568 seconds, concurrent requests make one failed refresh between them and use the client for the cached
    // access token.
    advanceFakeClock(testId, 568);
    foreach ConnectorClient|ai:Error result in getClientsConcurrently(provider, 10) {
        test:assertTrue(check result === firstClient, "Expected the client for the cached access token");
    }
    test:assertEquals(check sendWithCurrentClient(testId, provider), string `Bearer wif-access-token-${testId}-1`);
    test:assertEquals(getTokenExchangeRequests(testId).length(), 2);
    // At 571 seconds, the cached access token is past its fallback window, and the request inside the backoff
    // period returns the recorded error without calling the token endpoint.
    advanceFakeClock(testId, 3);
    ConnectorClient|ai:Error result = provider.getClient();
    if result !is ai:LlmError {
        test:assertFail("Expected the recorded ai:LlmError inside the backoff period");
    }
    test:assertTrue(result.message().includes("status 503"), result.message());
    test:assertEquals(getTokenExchangeRequests(testId).length(), 2);
    // At 574 seconds, the backoff period is over, and the token endpoint is called again.
    advanceFakeClock(testId, 3);
    ConnectorClient|ai:Error retried = provider.getClient();
    if retried !is ai:LlmError {
        test:assertFail("Expected an ai:LlmError from the token endpoint");
    }
    test:assertEquals(getTokenExchangeRequests(testId).length(), 3);
}

@test:Config
function testWorkloadIdentityRejectsNonPositiveLifetime() returns error? {
    string testId = "wif-zero-lifetime";
    // An access token with `expires_in` 0 would be refreshed on every request. It is treated as a failed exchange
    // that may be temporary, so the token endpoint is not called again inside the backoff period.
    WorkloadIdentityClientProvider provider = check workloadIdentityProvider(testId, expiresIn = 0);
    foreach int i in 0 ..< 3 {
        ConnectorClient|ai:Error result = provider.getClient();
        if result !is ai:LlmError {
            test:assertFail("Expected an ai:LlmError for an access token with expires_in 0");
        }
        test:assertTrue(result.message().includes("expires_in is 0"), result.message());
    }
    test:assertEquals(getTokenExchangeRequests(testId).length(), 1);
    advanceFakeClock(testId, 6);
    ConnectorClient|ai:Error retried = provider.getClient();
    if retried !is ai:LlmError {
        test:assertFail("Expected an ai:LlmError after the backoff period");
    }
    test:assertEquals(getTokenExchangeRequests(testId).length(), 2);
}

@test:Config
function testWorkloadIdentityExchangeFailure() returns error? {
    string testId = "wif-exchange-fails";
    ModelProvider provider = check new (workloadIdentityConfig(testId, failAfter = -1), GPT_4_1,
        authServiceUrl(testId));
    ai:ChatAssistantMessage|ai:Error chatResult = provider->chat([{role: ai:USER, content: "Hi"}]);
    if chatResult !is ai:Error {
        return error("Expected the chat request to fail");
    }
    test:assertTrue(chatResult.message().startsWith(
        "Workload Identity Federation token exchange failed with status 401"), chatResult.message());
    int|ai:Error generateResult = provider->generate(`Pick a number`);
    if generateResult !is ai:Error {
        return error("Expected the generate request to fail");
    }
    test:assertTrue(generateResult.message().includes("status 401"), generateResult.message());

    EmbeddingProvider embeddingProvider = check new (workloadIdentityConfig(testId, failAfter = -1),
        TEXT_EMBEDDING_3_SMALL, authServiceUrl(testId));
    ai:Embedding|ai:Error embedResult = embeddingProvider->embed(<ai:TextChunk>{content: "Hello"});
    test:assertTrue(embedResult is ai:Error);
    // No request reached the API.
    test:assertTrue(getAuthHeader(testId, "chat", "authorization") is error);
}

@test:Config
function testWorkloadIdentityTokenEndpointUnreachable() returns error? {
    ModelProvider provider = check new ({
        identityProviderId: IDENTITY_PROVIDER_ID,
        serviceAccountId: SERVICE_ACCOUNT_ID,
        identityToken: IDENTITY_TOKEN,
        tokenUrl: "http://localhost:8099/oauth/token"
    }, GPT_4_1, authServiceUrl("wif-unreachable"));
    ai:ChatAssistantMessage|ai:Error result = provider->chat([{role: ai:USER, content: "Hi"}]);
    test:assertTrue(result is ai:LlmConnectionError);
}

@test:Config
function testWorkloadIdentityDefaultTokenUrl() {
    WorkloadIdentityConfig config = {
        identityProviderId: IDENTITY_PROVIDER_ID,
        serviceAccountId: SERVICE_ACCOUNT_ID,
        identityToken: IDENTITY_TOKEN
    };
    test:assertEquals(config.tokenUrl, "https://auth.openai.com/oauth/token");
    test:assertEquals(config.identityTokenType, JWT);
}
