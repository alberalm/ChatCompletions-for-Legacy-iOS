//
//  CGAPIHelper.h
//  ChatGPT
//
//  Created by XML on 1/13/25.
//  Copyright (c) 2025 XML. All rights reserved.
//

#import <Foundation/Foundation.h>
#import "Base64.h"
#import "SVProgressHUD.h"

#import "CGMessage.h"
#import "CGConversation.h"

#define domain [CGAPIHelper currentBaseURL]
#define apiKey [CGAPIHelper currentAPIKey]

typedef NS_ENUM(NSInteger, CGAPIProviderType) {
    CGAPIProviderOpenAI = 0,
    CGAPIProviderOpenWebUI = 1
};

typedef NS_ENUM(NSInteger, CGAPIEndpointType) {
    CGAPIEndpointModels = 0,
    CGAPIEndpointChatCompletions = 1,
    CGAPIEndpointImageGenerations = 2,
    CGAPIEndpointMe = 3
};

extern NSString * const CGModelsDidUpdateNotification;
extern NSString * const CGProviderDidChangeNotification;
extern NSString * const CGWebSearchDidChangeNotification;
extern NSString * const CGDefaultOpenAIBaseURL;

//User settable params
#define updateChecks YES

#define UDCheckServer @"http://5.230.249.85:7530"
#define appVersion [[[NSBundle mainBundle] infoDictionary] objectForKey:@"CFBundleShortVersionString"]

#define VERSION_MIN(v)  ([[[UIDevice currentDevice] systemVersion] compare:v options:NSNumericSearch] != NSOrderedAscending)

#define IS_IPHONE_5 (fabs((double)[[UIScreen mainScreen] bounds].size.height - (double) 568) < DBL_EPSILON)
#define IS_IPHONE_4 (fabs((double)[[UIScreen mainScreen] bounds].size.height - (double) 480) < DBL_EPSILON)
#define IS_IPHONE_3GS (fabs((double)[[UIScreen mainScreen] bounds].size.height - (double) 240) < DBL_EPSILON)

@interface CGAPIHelper : NSObject

@property NSDictionary *currentAccount;

// Provider & configuration management
+ (CGAPIProviderType)currentProvider;
+ (void)setCurrentProvider:(CGAPIProviderType)provider;
+ (NSString *)providerDisplayName:(CGAPIProviderType)provider;

+ (NSString *)baseURLForProvider:(CGAPIProviderType)provider;
+ (void)setBaseURL:(NSString *)baseURL forProvider:(CGAPIProviderType)provider;
+ (NSString *)normalizedBaseURL:(NSString *)baseURL;

+ (NSString *)apiKeyForProvider:(CGAPIProviderType)provider;
+ (void)setAPIKey:(NSString *)key forProvider:(CGAPIProviderType)provider;

+ (NSString *)currentBaseURL;
+ (NSString *)currentAPIKey;

+ (NSString *)selectedModelForProvider:(CGAPIProviderType)provider;
+ (void)setSelectedModel:(NSString *)modelId forProvider:(CGAPIProviderType)provider;

+ (BOOL)isOpenWebUIWebSearchEnabled;
+ (void)setOpenWebUIWebSearchEnabled:(BOOL)enabled;
+ (BOOL)shouldEnableWebSearchForCurrentProvider;

+ (NSURL *)endpointURLForType:(CGAPIEndpointType)endpointType provider:(CGAPIProviderType)provider;
+ (BOOL)hasValidConfigurationForProvider:(CGAPIProviderType)provider missingReason:(NSString **)missingReason;
+ (BOOL)hasValidConfigurationForCurrentProvider:(NSString **)missingReason;

// Dynamic model fetching & caching
+ (NSArray *)cachedModelsForProvider:(CGAPIProviderType)provider;
+ (void)fetchModelsForProvider:(CGAPIProviderType)provider completion:(void (^)(NSArray *models, NSError *error, NSString *errorMessage))completion;
+ (NSString *)extractErrorMessageFromJSON:(id)parsedResponse;

+ (CGMessage*)convertTextCompletionResponse:(NSDictionary*)jsonMessage;
+ (CGMessage*)convertImageGenerationResponse:(NSDictionary*)jsonMessage;
+ (CGMessage*)loopErrorBack:(NSString*)errorMessage;

+ (NSString *)documentsDirectory;
+ (NSMutableArray*)loadConversations;

+ (void)checkForAppUpdate;
+ (void)checkForAPIKeyValidity;
+ (void)logInUserwithKey:(NSString*)key;
//Miscellaneous functions
+ (void)alert:(NSString*)title withMessage:(NSString*)message;

//Conversation saving, updating, loading and listing logic
+ (void)saveConversationWithArray:(NSMutableArray *)conversationArray withID:(NSString *)uuid withTitle:(NSString *)title;
+ (BOOL)deleteConversationWithUUID:(NSString *)uuid;
+ (BOOL)deleteAllConversations;

@end
