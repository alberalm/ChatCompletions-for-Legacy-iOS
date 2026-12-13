//
//  CGAPIHelper.m
//  ChatGPT
//
//  Created by XML on 1/13/25.
//  Copyright (c) 2025 XML. All rights reserved.
//

#import "CGAPIHelper.h"

NSString * const CGModelsDidUpdateNotification = @"CGModelsDidUpdateNotification";
NSString * const CGProviderDidChangeNotification = @"CGProviderDidChangeNotification";
NSString * const CGWebSearchDidChangeNotification = @"CGWebSearchDidChangeNotification";
NSString * const CGDefaultOpenAIBaseURL = @"https://api.openai.com";

static NSString * const CGProviderDefaultsKey = @"apiProvider";
static NSString * const CGOpenAIBaseURLDefaultsKey = @"openaiBaseURL";
static NSString * const CGOpenAIAPIKeyDefaultsKey = @"apiKey";
static NSString * const CGOpenWebUIBaseURLDefaultsKey = @"openwebuiBaseURL";
static NSString * const CGOpenWebUIAPIKeyDefaultsKey = @"openwebuiApiKey";
static NSString * const CGOpenWebUIWebSearchDefaultsKey = @"openwebuiWebSearch";
static NSString * const CGCompletionModelDefaultsKey = @"c-aiModel";

@implementation CGAPIHelper

+ (NSString *)providerIdentifier:(CGAPIProviderType)provider {
    return (provider == CGAPIProviderOpenWebUI) ? @"openwebui" : @"openai";
}

+ (CGAPIProviderType)currentProvider {
    NSString *stored = [[NSUserDefaults standardUserDefaults] stringForKey:CGProviderDefaultsKey];
    if ([stored isEqualToString:@"openwebui"]) {
        return CGAPIProviderOpenWebUI;
    }
    return CGAPIProviderOpenAI;
}

+ (void)setCurrentProvider:(CGAPIProviderType)provider {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:[self providerIdentifier:provider] forKey:CGProviderDefaultsKey];

    // Sync active completion model with the selected provider's saved model (if any)
    NSString *perProviderModelKey = [NSString stringWithFormat:@"c-aiModel_%@", [self providerIdentifier:provider]];
    NSString *savedModel = [defaults stringForKey:perProviderModelKey];
    if (savedModel.length > 0) {
        [defaults setObject:savedModel forKey:CGCompletionModelDefaultsKey];
    } else if (provider == CGAPIProviderOpenWebUI) {
        NSArray *cached = [self cachedModelsForProvider:provider];
        if (cached.count > 0 && [cached[0][@"id"] length] > 0) {
            [defaults setObject:cached[0][@"id"] forKey:CGCompletionModelDefaultsKey];
        } else {
            [defaults setObject:@"" forKey:CGCompletionModelDefaultsKey];
        }
    } else if ([[defaults stringForKey:CGCompletionModelDefaultsKey] length] == 0) {
        [defaults setObject:@"gpt-4o-mini" forKey:CGCompletionModelDefaultsKey];
    }

    [defaults synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:CGProviderDidChangeNotification object:@(provider)];
}

+ (NSString *)providerDisplayName:(CGAPIProviderType)provider {
    return (provider == CGAPIProviderOpenWebUI) ? @"OpenWebUI" : @"OpenAI";
}

+ (NSString *)normalizedBaseURL:(NSString *)baseURL {
    if (!baseURL) {
        return @"";
    }
    NSString *trimmed = [baseURL stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([trimmed hasSuffix:@"/"]) {
        trimmed = [trimmed substringToIndex:trimmed.length - 1];
    }
    if (trimmed.length > 0 && [trimmed rangeOfString:@"://"].location == NSNotFound) {
        trimmed = [@"https://" stringByAppendingString:trimmed];
    }
    return trimmed;
}

+ (NSString *)baseURLForProvider:(CGAPIProviderType)provider {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (provider == CGAPIProviderOpenWebUI) {
        NSString *url = [defaults stringForKey:CGOpenWebUIBaseURLDefaultsKey];
        return [self normalizedBaseURL:url];
    }
    NSString *url = [defaults stringForKey:CGOpenAIBaseURLDefaultsKey];
    NSString *normalized = [self normalizedBaseURL:url];
    return (normalized.length > 0) ? normalized : CGDefaultOpenAIBaseURL;
}

+ (void)setBaseURL:(NSString *)baseURL forProvider:(CGAPIProviderType)provider {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *normalized = [self normalizedBaseURL:baseURL];
    if (provider == CGAPIProviderOpenWebUI) {
        [defaults setObject:normalized forKey:CGOpenWebUIBaseURLDefaultsKey];
    } else {
        NSString *valueToSave = (normalized.length > 0) ? normalized : CGDefaultOpenAIBaseURL;
        [defaults setObject:valueToSave forKey:CGOpenAIBaseURLDefaultsKey];
    }
    [defaults synchronize];
}

+ (NSString *)apiKeyForProvider:(CGAPIProviderType)provider {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *key = (provider == CGAPIProviderOpenWebUI)
        ? [defaults stringForKey:CGOpenWebUIAPIKeyDefaultsKey]
        : [defaults stringForKey:CGOpenAIAPIKeyDefaultsKey];
    return [key stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
}

+ (void)setAPIKey:(NSString *)key forProvider:(CGAPIProviderType)provider {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *trimmed = [key stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    if (provider == CGAPIProviderOpenWebUI) {
        [defaults setObject:trimmed forKey:CGOpenWebUIAPIKeyDefaultsKey];
    } else {
        [defaults setObject:trimmed forKey:CGOpenAIAPIKeyDefaultsKey];
    }
    [defaults synchronize];
}

+ (NSString *)currentBaseURL {
    return [self baseURLForProvider:[self currentProvider]];
}

+ (NSString *)currentAPIKey {
    return [self apiKeyForProvider:[self currentProvider]];
}

+ (NSString *)selectedModelForProvider:(CGAPIProviderType)provider {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (provider == [self currentProvider]) {
        NSString *active = [defaults stringForKey:CGCompletionModelDefaultsKey];
        if (active.length > 0) {
            return active;
        }
    }
    NSString *perProviderKey = [NSString stringWithFormat:@"c-aiModel_%@", [self providerIdentifier:provider]];
    NSString *stored = [defaults stringForKey:perProviderKey];
    if (stored.length > 0) {
        return stored;
    }
    return (provider == CGAPIProviderOpenAI) ? @"gpt-4o-mini" : @"";
}

+ (void)setSelectedModel:(NSString *)modelId forProvider:(CGAPIProviderType)provider {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *trimmed = [modelId stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    NSString *perProviderKey = [NSString stringWithFormat:@"c-aiModel_%@", [self providerIdentifier:provider]];
    [defaults setObject:trimmed forKey:perProviderKey];
    if (provider == [self currentProvider]) {
        [defaults setObject:trimmed forKey:CGCompletionModelDefaultsKey];
    }
    [defaults synchronize];
}

+ (BOOL)isOpenWebUIWebSearchEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:CGOpenWebUIWebSearchDefaultsKey];
}

+ (void)setOpenWebUIWebSearchEnabled:(BOOL)enabled {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:enabled forKey:CGOpenWebUIWebSearchDefaultsKey];
    [defaults synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:CGWebSearchDidChangeNotification object:@(enabled)];
}

+ (BOOL)shouldEnableWebSearchForCurrentProvider {
    return ([self currentProvider] == CGAPIProviderOpenWebUI && [self isOpenWebUIWebSearchEnabled]);
}

+ (NSURL *)endpointURLForType:(CGAPIEndpointType)endpointType provider:(CGAPIProviderType)provider {
    NSString *base = [self baseURLForProvider:provider];
    if (base.length == 0) {
        return nil;
    }

    NSString *lowerBase = [base lowercaseString];
    NSString *path = @"";

    if (provider == CGAPIProviderOpenWebUI) {
        if ([lowerBase hasSuffix:@"/api/v1"]) {
            base = [base substringToIndex:base.length - 3]; // keep /api
            lowerBase = [base lowercaseString];
        }
        BOOL hasApiSuffix = [lowerBase hasSuffix:@"/api"];
        NSString *prefix = hasApiSuffix ? @"" : @"/api";

        switch (endpointType) {
            case CGAPIEndpointModels:
                path = [prefix stringByAppendingString:@"/models"];
                break;
            case CGAPIEndpointChatCompletions:
                path = [prefix stringByAppendingString:@"/chat/completions"];
                break;
            case CGAPIEndpointImageGenerations:
                path = [prefix stringByAppendingString:@"/v1/images/generations"];
                break;
            case CGAPIEndpointMe:
                path = [prefix stringByAppendingString:@"/v1/auths/"];
                break;
        }
    } else {
        BOOL hasV1Suffix = [lowerBase hasSuffix:@"/v1"];
        NSString *prefix = hasV1Suffix ? @"" : @"/v1";

        switch (endpointType) {
            case CGAPIEndpointModels:
                path = [prefix stringByAppendingString:@"/models"];
                break;
            case CGAPIEndpointChatCompletions:
                path = [prefix stringByAppendingString:@"/chat/completions"];
                break;
            case CGAPIEndpointImageGenerations:
                path = [prefix stringByAppendingString:@"/images/generations"];
                break;
            case CGAPIEndpointMe:
                path = [prefix stringByAppendingString:@"/me"];
                break;
        }
    }

    return [NSURL URLWithString:[base stringByAppendingString:path]];
}

+ (BOOL)hasValidConfigurationForProvider:(CGAPIProviderType)provider missingReason:(NSString **)missingReason {
    NSString *base = [self baseURLForProvider:provider];
    NSString *key = [self apiKeyForProvider:provider];

    if (base.length == 0 || [NSURL URLWithString:base] == nil) {
        if (missingReason) {
            *missingReason = [NSString stringWithFormat:@"Your %@ Base URL is missing or invalid. Please check Settings.", [self providerDisplayName:provider]];
        }
        return NO;
    }

    if (key.length == 0) {
        if (missingReason) {
            *missingReason = [NSString stringWithFormat:@"Your %@ API Key is missing. Please check Settings and enter your API Key.", [self providerDisplayName:provider]];
        }
        return NO;
    }

    return YES;
}

+ (BOOL)hasValidConfigurationForCurrentProvider:(NSString **)missingReason {
    return [self hasValidConfigurationForProvider:[self currentProvider] missingReason:missingReason];
}

+ (NSString *)cacheKeyForProvider:(CGAPIProviderType)provider {
    return [NSString stringWithFormat:@"cachedModels_%@", [self providerIdentifier:provider]];
}

+ (NSArray *)cachedModelsForProvider:(CGAPIProviderType)provider {
    NSArray *cached = [[NSUserDefaults standardUserDefaults] arrayForKey:[self cacheKeyForProvider:provider]];
    return [cached isKindOfClass:[NSArray class]] ? cached : @[];
}

+ (NSString *)extractErrorMessageFromJSON:(id)parsedResponse {
    if (![parsedResponse isKindOfClass:[NSDictionary class]]) {
        return nil;
    }
    NSDictionary *dict = (NSDictionary *)parsedResponse;

    id errorObj = dict[@"error"];
    if (errorObj) {
        if ([errorObj isKindOfClass:[NSDictionary class]]) {
            id msg = errorObj[@"message"];
            if ([msg isKindOfClass:[NSString class]] && [msg length] > 0) {
                return msg;
            }
            return [errorObj description];
        } else if ([errorObj isKindOfClass:[NSString class]] && [errorObj length] > 0) {
            return errorObj;
        }
    }

    id detailObj = dict[@"detail"];
    if (detailObj) {
        if ([detailObj isKindOfClass:[NSString class]] && [detailObj length] > 0) {
            return detailObj;
        } else if ([detailObj isKindOfClass:[NSArray class]] && [detailObj count] > 0) {
            id first = detailObj[0];
            if ([first isKindOfClass:[NSDictionary class]] && [first[@"msg"] isKindOfClass:[NSString class]]) {
                return first[@"msg"];
            }
            return [first description];
        }
    }

    return nil;
}

+ (NSArray *)normalizedModelsFromJSON:(id)parsedResponse {
    NSArray *rawList = nil;
    if ([parsedResponse isKindOfClass:[NSDictionary class]]) {
        id dataObj = parsedResponse[@"data"];
        if ([dataObj isKindOfClass:[NSArray class]]) {
            rawList = dataObj;
        } else if ([parsedResponse[@"models"] isKindOfClass:[NSArray class]]) {
            rawList = parsedResponse[@"models"];
        }
    } else if ([parsedResponse isKindOfClass:[NSArray class]]) {
        rawList = (NSArray *)parsedResponse;
    }

    if (!rawList) {
        return nil;
    }

    NSMutableArray *normalized = [NSMutableArray arrayWithCapacity:rawList.count];
    NSMutableSet *seenIds = [NSMutableSet set];

    for (id item in rawList) {
        NSString *modelId = nil;
        NSString *displayName = nil;
        NSString *ownedBy = @"";

        if ([item isKindOfClass:[NSDictionary class]]) {
            NSDictionary *dict = (NSDictionary *)item;
            if ([dict[@"id"] isKindOfClass:[NSString class]]) {
                modelId = dict[@"id"];
            } else if ([dict[@"model"] isKindOfClass:[NSString class]]) {
                modelId = dict[@"model"];
            } else if ([dict[@"name"] isKindOfClass:[NSString class]]) {
                modelId = dict[@"name"];
            }

            if ([dict[@"name"] isKindOfClass:[NSString class]] && [dict[@"name"] length] > 0) {
                displayName = dict[@"name"];
            } else {
                displayName = modelId;
            }

            if ([dict[@"owned_by"] isKindOfClass:[NSString class]]) {
                ownedBy = dict[@"owned_by"];
            }
        } else if ([item isKindOfClass:[NSString class]]) {
            modelId = (NSString *)item;
            displayName = modelId;
        }

        if (modelId.length > 0 && ![seenIds containsObject:modelId]) {
            [seenIds addObject:modelId];
            [normalized addObject:@{
                @"id": modelId,
                @"name": displayName ?: modelId,
                @"owned_by": ownedBy ?: @""
            }];
        }
    }

    [normalized sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];
    }];

    return [normalized copy];
}

+ (void)fetchModelsForProvider:(CGAPIProviderType)provider completion:(void (^)(NSArray *models, NSError *error, NSString *errorMessage))completion {
    NSString *missingReason = nil;
    if (![self hasValidConfigurationForProvider:provider missingReason:&missingReason]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) {
                completion(nil, nil, missingReason);
            }
        });
        return;
    }

    NSURL *modelsEndpoint = [self endpointURLForType:CGAPIEndpointModels provider:provider];
    NSString *key = [self apiKeyForProvider:provider];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        if (!modelsEndpoint) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) {
                    completion(nil, nil, @"Invalid Base URL.");
                }
            });
            return;
        }

        NSURLResponse *response = nil;
        NSError *error = nil;
        NSMutableURLRequest *request = [[NSMutableURLRequest alloc] init];
        [request setURL:modelsEndpoint];
        [request setHTTPMethod:@"GET"];
        [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
        [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        [request setValue:[NSString stringWithFormat:@"Bearer %@", key] forHTTPHeaderField:@"Authorization"];

        NSData *data = [NSURLConnection sendSynchronousRequest:request returningResponse:&response error:&error];

        if (!data) {
            NSString *msg = [NSString stringWithFormat:@"Could not connect to %@. Please check the Base URL and your internet connection.", [self providerDisplayName:provider]];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) {
                    completion(nil, error, msg);
                }
            });
            return;
        }

        NSError *jsonError = nil;
        id parsedResponse = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonError];
        if (!parsedResponse) {
            NSString *rawString = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
            NSString *msg = @"Server returned an invalid response while fetching models. Please verify your Base URL.";
            if (rawString.length > 0 && rawString.length < 180) {
                msg = [NSString stringWithFormat:@"Unexpected server response: %@", rawString];
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) {
                    completion(nil, jsonError, msg);
                }
            });
            return;
        }

        NSString *apiErrorMessage = [self extractErrorMessageFromJSON:parsedResponse];
        if (apiErrorMessage) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) {
                    completion(nil, nil, apiErrorMessage);
                }
            });
            return;
        }

        NSArray *models = [self normalizedModelsFromJSON:parsedResponse];
        if (!models) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) {
                    completion(nil, nil, @"Unexpected models format received from server.");
                }
            });
            return;
        }

        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        [defaults setObject:models forKey:[self cacheKeyForProvider:provider]];

        // Auto-select first model if none is set yet (or if OpenWebUI still had the OpenAI default not present on server)
        if (models.count > 0) {
            NSString *firstId = models[0][@"id"];
            NSString *currentSelected = [self selectedModelForProvider:provider];
            BOOL hasCurrentInList = NO;
            for (NSDictionary *m in models) {
                if ([m[@"id"] isEqualToString:currentSelected]) {
                    hasCurrentInList = YES;
                    break;
                }
            }
            if (currentSelected.length == 0 ||
                (provider == CGAPIProviderOpenWebUI && [currentSelected isEqualToString:@"gpt-4o-mini"] && !hasCurrentInList)) {
                [self setSelectedModel:firstId forProvider:provider];
            }
        }
        [defaults synchronize];

        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:CGModelsDidUpdateNotification object:@(provider)];
            if (completion) {
                completion(models, nil, nil);
            }
        });
    });
}

+ (void)checkForAppUpdate {
    //this is just via the "XML Update Server"
    //disable this if you'd like (check the header)
    if(updateChecks == YES) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            NSURL *randomEndpoint = [NSURL URLWithString:[NSString stringWithFormat:@"%@/update?v=%@", UDCheckServer, appVersion]];
            NSURLResponse *response;
            NSError *error;
            
            NSMutableURLRequest *request = [[NSMutableURLRequest alloc] init];
            [request setURL:randomEndpoint];
            [request setHTTPMethod:@"GET"];
            [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
            
            NSData *data = [NSURLConnection sendSynchronousRequest:request returningResponse:&response error:&error];
            
            if(data) {
                NSDictionary *response = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
                
                NSNumber *update = response[@"outdated"];
                NSString *message = response[@"message"];
                
                if ([update intValue] == 1) {
                    [CGAPIHelper alert:@"Good news!" withMessage:message];
                } else {
                    return;
                }
            } else {
                return;
            }

        });
    }
    return;
}

+ (void)checkForAPIKeyValidity {
    CGAPIProviderType provider = [self currentProvider];
    [self fetchModelsForProvider:provider completion:^(NSArray *models, NSError *error, NSString *errorMessage) {
        if (!models) {
            if (errorMessage.length > 0) {
                [CGAPIHelper alert:(error ? @"Connection Error" : @"Warning") withMessage:errorMessage];
            } else {
                [CGAPIHelper alert:@"Fatal Error" withMessage:@"An unknown error has occured."];
            }
        }
    }];
}

+ (void)logInUserwithKey:(NSString*)key {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSURL *randomEndpoint = [self endpointURLForType:CGAPIEndpointMe provider:[self currentProvider]];
        NSURLResponse *response = nil;
        NSError *error = nil;
        
        NSMutableURLRequest *request = [[NSMutableURLRequest alloc] init];
        [request setURL:randomEndpoint];
        [request setHTTPMethod:@"GET"];
        [request setHTTPBody:nil];
        [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        [request setValue:[NSString stringWithFormat:@"Bearer %@", key] forHTTPHeaderField:@"Authorization"];
        NSData *data = [NSURLConnection sendSynchronousRequest:request returningResponse:&response error:&error];
        
        if(data) {
            NSDictionary* parsedResponse = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
            NSDictionary *errorDict = [parsedResponse objectForKey:@"error"];
            if(errorDict) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [CGAPIHelper alert:@"Warning" withMessage:[NSString stringWithFormat:@"%@", [errorDict objectForKey:@"message"]]];
                    [NSNotificationCenter.defaultCenter postNotificationName:@"LOG-IN FAILURE" object:nil];
                });
                
                return;
            }
            [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"hasLoggedInUser"];
            
            [[NSUserDefaults standardUserDefaults] setObject:parsedResponse[@"email"] forKey:@"email"];
            [[NSUserDefaults standardUserDefaults] setObject:parsedResponse[@"name"] forKey:@"username"];
            [[NSUserDefaults standardUserDefaults] synchronize];
            
            id pictureValue = parsedResponse[@"picture"];
            if (pictureValue && pictureValue != [NSNull null]) {
                NSURL *imageURL = [NSURL URLWithString:pictureValue];
                if (imageURL) {
                    NSData *imageData = [NSData dataWithContentsOfURL:imageURL];
                    if (imageData) {
                        NSString *docsDirectory = [self documentsDirectory];
                        NSString *filePath = [docsDirectory stringByAppendingPathComponent:@"avatar.png"];
                        BOOL success = [imageData writeToFile:filePath options:NSDataWritingAtomic error:&error];
                        if (!success) {
                            [self alert:@"Error" withMessage:@"An error occured when trying to download the user avatar."];
                        }
                    }
                }
            }

            
            [[NSUserDefaults standardUserDefaults] setObject:key forKey:@"apiKey"];
            [NSNotificationCenter.defaultCenter postNotificationName:@"LOG-IN VALID" object:nil];
        } else if(!data) {
            [NSNotificationCenter.defaultCenter postNotificationName:@"LOG-IN FAILURE" object:nil];
            return;
        }
            
    });
}

+ (NSString *)documentsDirectory {
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    return paths.firstObject ?: NSTemporaryDirectory();
}

+ (void)saveConversationWithArray:(NSMutableArray *)conversationArray withID:(NSString *)uuid withTitle:(NSString *)title{
    NSMutableArray *messagesArray = [NSMutableArray array];
    for (CGMessage *message in conversationArray) {
        NSMutableDictionary *messageDict = [@{
                                              @"name": message.author ?: @"You",
                                              @"role": message.role ?: @"user",
                                              @"type": @(message.type),
                                              @"message": message.content ?: @""
                                              } mutableCopy];
        
        if (message.imageHash) {
            messageDict[@"image"] = @{@"url": [NSString stringWithFormat:@"data:image/jpeg;base64,%@", message.imageHash]};
        }
        
        [messagesArray addObject:messageDict];
    }

    
    NSDateFormatter *dateFormatter = [[NSDateFormatter alloc] init];
    [dateFormatter setDateFormat:@"dd-MM-yyyy"];
    NSString *dateString = [dateFormatter stringFromDate:[NSDate date]];
    
    NSString *ConvTitle = title;
    if([title isEqualToString:@"Chat"]) {
        ConvTitle = [NSString stringWithFormat:@"Chat, at %@", dateString];
    }
    NSDictionary *conversationDict = @{
                                       @"conversationID": uuid,
                                       @"title": ConvTitle,
                                       @"createdAt": dateString,
                                       @"messages": messagesArray
                                       }; //add exact time measurements to edits
    
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:conversationDict options:NSJSONWritingPrettyPrinted error:nil];

    NSURL *fileURL = [NSURL fileURLWithPath:[[self documentsDirectory] stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.json", uuid]]];
    // Write data using writeToURL]
    BOOL success = [jsonData writeToURL:fileURL options:NSDataWritingAtomic error:nil];
    if (success)
        return;
}

+ (NSMutableArray*)loadConversations {
    NSMutableArray *conversations = [NSMutableArray array];
    
    NSString *directoryPath = [self documentsDirectory];
    NSArray *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:directoryPath error:nil];
    
    for (NSString *fileName in files) {
        if (![fileName hasSuffix:@".json"]) continue;
        NSString *filePath = [directoryPath stringByAppendingPathComponent:fileName];
        NSData *data = [NSData dataWithContentsOfFile:filePath];
        NSDictionary *conversationDict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        
        CGConversation *conversation = CGConversation.new;
        conversation.uuid = conversationDict[@"conversationID"];
        conversation.title = conversationDict[@"title"];
        conversation.creationDate = conversationDict[@"createdAt"];
        conversation.messages = [NSMutableArray array];
        
        NSArray *messagesArray = conversationDict[@"messages"];
        conversation.messageCount = (int)messagesArray.count;
        
        for (NSDictionary *messageDict in messagesArray) {
            CGMessage *message = CGMessage.new;
            message.role = messageDict[@"role"];
            message.type = [messageDict[@"type"] intValue];
            message.content = messageDict[@"message"];
            
            float contentWidth = UIScreen.mainScreen.bounds.size.width - 63;
            CGSize textSize = [message.content sizeWithFont:[UIFont systemFontOfSize:15]
                                             constrainedToSize:CGSizeMake(contentWidth, MAXFLOAT)
                                                 lineBreakMode:NSLineBreakByWordWrapping];
            message.contentHeight = textSize.height + 50;
            
            message.author = messageDict[@"name"];
            if(message.type == 1) {
                //hmm
                NSString *filePath = [directoryPath stringByAppendingPathComponent:@"avatar.png"];
                UIImage *image = [UIImage imageWithContentsOfFile:filePath];
                
                if (image) {
                    message.avatar = image;
                } else {
                    message.avatar = [UIImage imageNamed:@"defaultUserAvatar"];
                }
            } else if(message.type == 2) {
                message.avatar = [UIImage imageNamed:@"defaultAssistantAvatar"];
            }
            
            
            
            if (messageDict[@"image"] && [messageDict[@"image"] isKindOfClass:[NSDictionary class]]) {
                NSString *imageURL = messageDict[@"image"][@"url"];
                if ([imageURL hasPrefix:@"data:image/jpeg;base64,"]) {
                    NSString *base64String = [imageURL stringByReplacingOccurrencesOfString:@"data:image/jpeg;base64," withString:@""];
                    
                    NSData *imageData = [NSData dataWithBase64EncodedString:base64String];
                    message.imageHash = base64String;
                    message.imageAttachment = [UIImage imageWithData:imageData];
                }
            

            }
            [conversation.messages addObject:message];
        }
        [conversations addObject:conversation];
    }
    return conversations;
}

+ (BOOL)deleteConversationWithUUID:(NSString *)uuid {
    NSString *filePath = [[self documentsDirectory] stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.json", uuid]];
    NSFileManager *fileManager = [NSFileManager defaultManager];
    
    if ([fileManager fileExistsAtPath:filePath]) {
        BOOL success = [fileManager removeItemAtPath:filePath error:nil];
        if (success) {
            return YES;
        } else {
            [CGAPIHelper alert:@"Error" withMessage:@"An error occured when trying to delete this conversation."];
            return NO;
        }
        
    } else {
        [CGAPIHelper alert:@"Error" withMessage:@"An error occured when trying to delete this conversation."];
        return NO;
    }
}

+ (BOOL)deleteAllConversations {
    NSString *docsDirectory = [self documentsDirectory];
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSError *error;
    
    NSArray *files = [fileManager contentsOfDirectoryAtPath:docsDirectory error:&error];
    BOOL allDeleted = YES;
    
    for(NSString *file in files) {
        if([file.pathExtension isEqualToString:@"json"]) {
            NSString *filePath = [docsDirectory stringByAppendingPathComponent:file];
            BOOL success = [fileManager  removeItemAtPath:filePath error:&error];
            
            if(!success) {
                allDeleted = NO;
            }
        }
    }
    
    if(!allDeleted) {
        [CGAPIHelper alert:@"Error" withMessage:@"An error occured while trying to delete conversations."];
    }
    return allDeleted;
}
+ (NSString *)formattedSourcesFromCompletionJSON:(NSDictionary *)jsonMessage existingContent:(NSString *)existingContent {
    if (![jsonMessage isKindOfClass:[NSDictionary class]]) {
        return @"";
    }
    NSArray *sources = jsonMessage[@"sources"];
    if (![sources isKindOfClass:[NSArray class]] || sources.count == 0) {
        return @"";
    }

    NSMutableArray *lines = [NSMutableArray array];
    NSMutableSet *seenURLs = [NSMutableSet set];

    for (id item in sources) {
        if (![item isKindOfClass:[NSDictionary class]]) {
            continue;
        }
        NSArray *metadataList = item[@"metadata"];
        if (![metadataList isKindOfClass:[NSArray class]]) {
            continue;
        }
        for (id meta in metadataList) {
            if (![meta isKindOfClass:[NSDictionary class]]) {
                continue;
            }
            NSString *urlString = meta[@"source"];
            if (![urlString isKindOfClass:[NSString class]] || urlString.length == 0) {
                continue;
            }
            NSString *lowerURL = [urlString lowercaseString];
            if (![lowerURL hasPrefix:@"http://"] && ![lowerURL hasPrefix:@"https://"]) {
                continue;
            }
            if ([seenURLs containsObject:urlString] || (existingContent && [existingContent rangeOfString:urlString].location != NSNotFound)) {
                continue;
            }
            [seenURLs addObject:urlString];

            NSString *title = nil;
            if ([meta[@"title"] isKindOfClass:[NSString class]] && [meta[@"title"] length] > 0) {
                title = meta[@"title"];
            } else if ([item[@"source"] isKindOfClass:[NSDictionary class]] && [item[@"source"][@"name"] isKindOfClass:[NSString class]]) {
                title = item[@"source"][@"name"];
            }

            if (title.length > 0 && ![title isEqualToString:urlString]) {
                [lines addObject:[NSString stringWithFormat:@"- [%@](%@)", title, urlString]];
            } else {
                [lines addObject:[NSString stringWithFormat:@"- %@", urlString]];
            }
        }
    }

    if (lines.count == 0) {
        return @"";
    }
    return [NSString stringWithFormat:@"\n\n**Sources:**\n%@", [lines componentsJoinedByString:@"\n"]];
}

+ (CGMessage*)convertTextCompletionResponse:(NSDictionary*)jsonMessage {
    NSArray *choices = [jsonMessage isKindOfClass:[NSDictionary class]] ? jsonMessage[@"choices"] : nil;
    if (![choices isKindOfClass:[NSArray class]] || choices.count == 0) {
        return [self loopErrorBack:@"The server returned an unexpected response without any completion choices."];
    }
    NSDictionary *firstChoice = choices[0];
    NSDictionary *messageDict = [firstChoice isKindOfClass:[NSDictionary class]] ? firstChoice[@"message"] : nil;
    if (![messageDict isKindOfClass:[NSDictionary class]]) {
        return [self loopErrorBack:@"The server returned an unexpected message payload."];
    }

    CGMessage *newAssistantResponseMessage = CGMessage.new;

    newAssistantResponseMessage.author = [self providerDisplayName:[self currentProvider]];
    id rawContent = [messageDict objectForKey:@"content"];
    NSString *contentString = [rawContent isKindOfClass:[NSString class]] ? rawContent : ([rawContent description] ?: @"");

    NSString *sourcesAppendix = [self formattedSourcesFromCompletionJSON:jsonMessage existingContent:contentString];
    if (sourcesAppendix.length > 0) {
        contentString = [contentString stringByAppendingString:sourcesAppendix];
    }

    newAssistantResponseMessage.content = contentString;
    newAssistantResponseMessage.role = [messageDict objectForKey:@"role"] ?: @"assistant";
    if(VERSION_MIN(@"7.0")) {
        newAssistantResponseMessage.avatar = [UIImage imageNamed:@"iOS7AssistantAvatar"];
    } else {
        newAssistantResponseMessage.avatar = [UIImage imageNamed:@"defaultAssistantAvatar"];
    }
    newAssistantResponseMessage.type = 2; //AI Message is 2, user 1, errors 3
    newAssistantResponseMessage.indestructible = YES;

    float contentWidth = UIScreen.mainScreen.bounds.size.width - 63;
    CGSize textSize = [newAssistantResponseMessage.content sizeWithFont:[UIFont systemFontOfSize:15] constrainedToSize:CGSizeMake(contentWidth, MAXFLOAT) lineBreakMode:NSLineBreakByWordWrapping];
    newAssistantResponseMessage.contentHeight = textSize.height + 50;

    return newAssistantResponseMessage;
}

+ (CGMessage*)convertImageGenerationResponse:(NSDictionary*)jsonMessage {
    NSArray *dataArray = [jsonMessage isKindOfClass:[NSDictionary class]] ? jsonMessage[@"data"] : nil;
    if (![dataArray isKindOfClass:[NSArray class]] || dataArray.count == 0) {
        return [self loopErrorBack:@"The server did not return any generated image data."];
    }
    NSDictionary *firstData = dataArray[0];
    if (![firstData isKindOfClass:[NSDictionary class]] || !firstData[@"b64_json"]) {
        return [self loopErrorBack:@"Image generation response format is not supported by this provider."];
    }

    CGMessage *newAssistantResponseMessage = CGMessage.new;

    newAssistantResponseMessage.author = [self providerDisplayName:[self currentProvider]];
    newAssistantResponseMessage.content = firstData[@"revised_prompt"] ?: @"";
    newAssistantResponseMessage.imageHash = firstData[@"b64_json"];

    NSData *imageData = [NSData dataWithBase64EncodedString:firstData[@"b64_json"]];
    newAssistantResponseMessage.imageAttachment = [UIImage imageWithData:imageData];

    newAssistantResponseMessage.role = @"assistant";
    if(VERSION_MIN(@"7.0")) {
        newAssistantResponseMessage.avatar = [UIImage imageNamed:@"iOS7AssistantAvatar"];
    } else {
        newAssistantResponseMessage.avatar = [UIImage imageNamed:@"defaultAssistantAvatar"];
    }
    newAssistantResponseMessage.type = 2; //AI Message is 2, user 1, errors 3
    newAssistantResponseMessage.indestructible = YES;

    float contentWidth = UIScreen.mainScreen.bounds.size.width - 63;
    CGSize textSize = [newAssistantResponseMessage.content sizeWithFont:[UIFont systemFontOfSize:15] constrainedToSize:CGSizeMake(contentWidth, MAXFLOAT) lineBreakMode:NSLineBreakByWordWrapping];
    newAssistantResponseMessage.contentHeight = textSize.height + 50;

    return newAssistantResponseMessage;
}
+ (CGMessage*)loopErrorBack:(NSString*)errorMessage {
    CGMessage *newError = CGMessage.new;
    
    newError.author = @"ChatGPT";
    newError.content = errorMessage;
    newError.type = 2; //AI Message is 2, user 1, errors 3 //temporary at 2
    newError.indestructible = YES;
    
    if(VERSION_MIN(@"7.0")) {
        newError.avatar = [UIImage imageNamed:@"iOS7AssistantAvatar"];
    } else {
        newError.avatar = [UIImage imageNamed:@"defaultAssistantAvatar"];
    }
    
    float contentWidth = UIScreen.mainScreen.bounds.size.width - 63;
    CGSize textSize = [newError.content sizeWithFont:[UIFont systemFontOfSize:15] constrainedToSize:CGSizeMake(contentWidth, MAXFLOAT) lineBreakMode:NSLineBreakByWordWrapping];
    newError.contentHeight = textSize.height + 50;
    return newError;
}


+ (void)alert:(NSString*)title withMessage:(NSString*)message{
	dispatch_async(dispatch_get_main_queue(), ^{
		UIAlertView *alert = [UIAlertView.alloc
                              initWithTitle: title
                              message: message
                              delegate: nil
                              cancelButtonTitle:@"OK"
                              otherButtonTitles:nil];
		[alert show];
	});
}




@end
