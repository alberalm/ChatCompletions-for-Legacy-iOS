//
//  CGAPICommunicator.m
//  ChatGPT
//
//  Created by XML on 1/13/25.
//  Copyright (c) 2025 XML. All rights reserved.
//

#import "CGAPICommunicator.h"

@implementation CGAPICommunicator

+ (NSDictionary *)performJSONPostToURL:(NSURL *)endpoint
                              withBody:(NSDictionary *)body
                                apiKey:(NSString *)key
                              provider:(CGAPIProviderType)provider
                          errorMessage:(NSString **)outErrorMessage {
    if (!endpoint) {
        if (outErrorMessage) {
            *outErrorMessage = @"The configured Base URL is invalid. Please check Settings.";
        }
        return nil;
    }

    NSURLResponse *response = nil;
    NSError *error = nil;
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:body options:0 error:&error];
    if (!jsonData) {
        if (outErrorMessage) {
            *outErrorMessage = @"Failed to serialize request payload.";
        }
        return nil;
    }

    NSMutableURLRequest *request = [[NSMutableURLRequest alloc] init];
    [request setURL:endpoint];
    [request setHTTPMethod:@"POST"];
    [request setHTTPBody:jsonData];
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    [request setValue:[NSString stringWithFormat:@"Bearer %@", key] forHTTPHeaderField:@"Authorization"];

    NSData *data = [NSURLConnection sendSynchronousRequest:request returningResponse:&response error:&error];
    if (!data) {
        NSLog(@"%@", error);
        if (outErrorMessage) {
            *outErrorMessage = [NSString stringWithFormat:@"Please make sure you're **connected to a Wi-Fi network or have cellular data enabled**. Cannot connect to %@ at the moment. **Please try again later.**", [CGAPIHelper providerDisplayName:provider]];
        }
        return nil;
    }

    NSError *jsonError = nil;
    id parsedResponse = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonError];
    if (![parsedResponse isKindOfClass:[NSDictionary class]]) {
        if (outErrorMessage) {
            NSString *raw = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
            if (raw.length > 0 && raw.length < 240) {
                *outErrorMessage = [NSString stringWithFormat:@"Unexpected server response: %@", raw];
            } else {
                *outErrorMessage = [NSString stringWithFormat:@"%@ returned an invalid response. Please check your Base URL and API Key in Settings.", [CGAPIHelper providerDisplayName:provider]];
            }
        }
        return nil;
    }

    NSString *apiError = [CGAPIHelper extractErrorMessageFromJSON:parsedResponse];
    if (apiError) {
        if (outErrorMessage) {
            *outErrorMessage = apiError;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [CGAPIHelper alert:@"Warning" withMessage:apiError];
        });
        return nil;
    }

    return (NSDictionary *)parsedResponse;
}

+ (void)postVisualError:(NSString *)message {
    CGMessage *visualEM = [CGAPIHelper loopErrorBack:message];
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:@"AI RESPONSE" object:visualEM];
    });
}

+ (void)createChatCompletionwithContent:(NSMutableArray *)content {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:@"THINK STATUS" object:nil];
        [UIApplication sharedApplication].networkActivityIndicatorVisible = YES;

        CGAPIProviderType provider = [CGAPIHelper currentProvider];
        NSString *missingReason = nil;
        if (![CGAPIHelper hasValidConfigurationForProvider:provider missingReason:&missingReason]) {
            [UIApplication sharedApplication].networkActivityIndicatorVisible = NO;
            [self postVisualError:missingReason];
            [CGAPIHelper alert:@"Configuration Required" withMessage:missingReason];
            return;
        }

        NSString *model = [CGAPIHelper selectedModelForProvider:provider];
        if (!model || [model length] == 0) {
            if (provider == CGAPIProviderOpenWebUI) {
                [UIApplication sharedApplication].networkActivityIndicatorVisible = NO;
                NSString *msg = @"No model is selected for OpenWebUI. Please open Settings and select a model.";
                [self postVisualError:msg];
                [CGAPIHelper alert:@"Missing Model" withMessage:msg];
                return;
            }
            [CGAPIHelper alert:@"Missing Model" withMessage:@"Please re-check your model settings. Your model was set back to 'gpt-4o-mini' for this session."];
            model = @"gpt-4o-mini";
        }

        NSMutableArray *messagesArray = [NSMutableArray array];
        for (CGMessage *message in content) {
            if (message.type == 2 && message.imageHash != nil) {
                continue;
            }

            NSMutableDictionary *messageDict = [NSMutableDictionary dictionary];
            [messageDict setObject:(message.role ?: @"user") forKey:@"role"];

            if (message.imageHash) {
                NSMutableArray *contentArray = [NSMutableArray array];
                if (message.content && message.content.length > 0) {
                    [contentArray addObject:@{
                        @"type": @"text",
                        @"text": message.content
                    }];
                }
                [contentArray addObject:@{
                    @"type": @"image_url",
                    @"image_url": @{@"url": [NSString stringWithFormat:@"data:image/jpeg;base64,%@", message.imageHash]}
                }];
                [messageDict setObject:contentArray forKey:@"content"];
            } else {
                [messageDict setObject:(message.content ?: @"") forKey:@"content"];
            }

            [messagesArray addObject:messageDict];
        }

        NSMutableDictionary *body = [NSMutableDictionary dictionaryWithDictionary:@{
            @"model": model,
            @"messages": messagesArray
        }];
        if ([CGAPIHelper shouldEnableWebSearchForCurrentProvider]) {
            body[@"features"] = @{@"web_search": @YES};
        }

        NSURL *chatCompletionEndpoint = [CGAPIHelper endpointURLForType:CGAPIEndpointChatCompletions provider:provider];
        NSString *key = [CGAPIHelper apiKeyForProvider:provider];
        NSString *errorMessage = nil;
        NSDictionary *parsedResponse = [self performJSONPostToURL:chatCompletionEndpoint
                                                         withBody:body
                                                           apiKey:key
                                                         provider:provider
                                                     errorMessage:&errorMessage];
        [UIApplication sharedApplication].networkActivityIndicatorVisible = NO;

        if (!parsedResponse) {
            [self postVisualError:(errorMessage ?: @"An unknown error occurred.")];
            return;
        }

        CGMessage *convertedMessage = [CGAPIHelper convertTextCompletionResponse:parsedResponse];
        dispatch_async(dispatch_get_main_queue(), ^{
            [NSNotificationCenter.defaultCenter postNotificationName:@"AI RESPONSE" object:convertedMessage];
        });
    });
}

+ (void)createImageGenerationWithContent:(NSString *)content {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:@"THINK STATUS" object:nil];
        [UIApplication sharedApplication].networkActivityIndicatorVisible = YES;

        CGAPIProviderType provider = [CGAPIHelper currentProvider];
        NSString *missingReason = nil;
        if (![CGAPIHelper hasValidConfigurationForProvider:provider missingReason:&missingReason]) {
            [UIApplication sharedApplication].networkActivityIndicatorVisible = NO;
            [self postVisualError:missingReason];
            [CGAPIHelper alert:@"Configuration Required" withMessage:missingReason];
            return;
        }

        NSString *model = [[NSUserDefaults standardUserDefaults] objectForKey:@"i-aiModel"];
        if (!model || [model length] == 0) {
            [CGAPIHelper alert:@"Missing Model" withMessage:@"Please re-check your model settings. Your model was set back to 'dall-e-3' for this session."];
            model = @"dall-e-3";
        }

        NSDictionary *body = @{
            @"model": model,
            @"prompt": (content ?: @""),
            @"n": @1,
            @"size": @"1024x1024",
            @"response_format": @"b64_json"
        };

        NSURL *imageEndpoint = [CGAPIHelper endpointURLForType:CGAPIEndpointImageGenerations provider:provider];
        NSString *key = [CGAPIHelper apiKeyForProvider:provider];
        NSString *errorMessage = nil;
        NSDictionary *parsedResponse = [self performJSONPostToURL:imageEndpoint
                                                         withBody:body
                                                           apiKey:key
                                                         provider:provider
                                                     errorMessage:&errorMessage];
        [UIApplication sharedApplication].networkActivityIndicatorVisible = NO;

        if (!parsedResponse) {
            [self postVisualError:(errorMessage ?: @"An unknown error occurred.")];
            return;
        }

        CGMessage *convertedMessage = [CGAPIHelper convertImageGenerationResponse:parsedResponse];
        dispatch_async(dispatch_get_main_queue(), ^{
            [NSNotificationCenter.defaultCenter postNotificationName:@"AI RESPONSE" object:convertedMessage];
        });
    });
}

@end
