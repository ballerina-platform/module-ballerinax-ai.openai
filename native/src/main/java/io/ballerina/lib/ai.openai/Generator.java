/*
 * Copyright (c) 2025, WSO2 LLC. (https://www.wso2.com).
 *
 * WSO2 LLC. licenses this file to you under the Apache License,
 * Version 2.0 (the "License"); you may not use this file except
 * in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing,
 * software distributed under the License is distributed on an
 * "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
 * KIND, either express or implied. See the License for the
 * specific language governing permissions and limitations
 * under the License.
 */
package io.ballerina.lib.ai.openai;

import io.ballerina.runtime.api.Environment;
import io.ballerina.runtime.api.Module;
import io.ballerina.runtime.api.utils.StringUtils;
import io.ballerina.runtime.api.values.BObject;
import io.ballerina.runtime.api.values.BString;
import io.ballerina.runtime.api.values.BTypedesc;

/**
 * This class provides the native function to generate a response from an OpenAI model.
 *
 * @since 1.0.0
 */
public class Generator {
    private static final Module MODULE = new Module("ballerinax", "ai.openai", "1");

    public static Object generate(Environment env, BObject modelProvider,
                                  BObject prompt, BTypedesc expectedResponseTypedesc) {
        BString apiType = (BString) modelProvider.get(StringUtils.fromString("apiType"));

        if (apiType != null && "responses".equals(apiType.getValue())) {
            return env.getRuntime().callFunction(
                    MODULE, "generateLlmResponseViaResponses", null,
                    modelProvider.get(StringUtils.fromString("clientProvider")),
                    modelProvider.get(StringUtils.fromString("headers")),
                    modelProvider.get(StringUtils.fromString("modelType")),
                    modelProvider.get(StringUtils.fromString("temperature")),
                    modelProvider.get(StringUtils.fromString("maxTokens")),
                    modelProvider.get(StringUtils.fromString("reasoning")),
                    modelProvider.get(StringUtils.fromString("requestOptions")),
                    prompt, expectedResponseTypedesc);
        }

        // Default: Chat Completions (existing behavior)
        return env.getRuntime().callFunction(
                MODULE, "generateLlmResponse", null,
                modelProvider.get(StringUtils.fromString("clientProvider")),
                modelProvider.get(StringUtils.fromString("headers")),
                modelProvider.get(StringUtils.fromString("modelType")),
                modelProvider.get(StringUtils.fromString("temperature")),
                modelProvider.get(StringUtils.fromString("maxTokens")),
                modelProvider.get(StringUtils.fromString("reasoning")),
                modelProvider.get(StringUtils.fromString("requestOptions")),
                prompt, expectedResponseTypedesc);
    }
}
