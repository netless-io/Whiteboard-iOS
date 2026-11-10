//
//  WhiteBaseCallbacks.m
//  WhiteSDK
//
//  Created by yleaf on 2019/3/1.
//

#import "WhiteCommonCallbacks.h"
#import <math.h>

@implementation WhiteInitializationStateChangeEvent
- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    if (![dictionary isKindOfClass:NSDictionary.class] ||
        ![dictionary[@"schemaVersion"] isKindOfClass:NSNumber.class] || [dictionary[@"schemaVersion"] doubleValue] != 1 ||
        ![dictionary[@"attemptId"] isKindOfClass:NSString.class] || ![dictionary[@"attemptId"] length] ||
        ![dictionary[@"eventId"] isKindOfClass:NSString.class] || ![dictionary[@"eventId"] length] ||
        ![dictionary[@"clockDomain"] isKindOfClass:NSString.class] || ![dictionary[@"clockDomain"] length] ||
        ![dictionary[@"sourceEpochMs"] isKindOfClass:NSNumber.class] ||
        ![dictionary[@"sourceMonoMs"] isKindOfClass:NSNumber.class] ||
        !isfinite([dictionary[@"sourceEpochMs"] doubleValue]) || !isfinite([dictionary[@"sourceMonoMs"] doubleValue])) return nil;
    if ((self = [super init])) {
        _schemaVersion = 1;
        _attemptId = [dictionary[@"attemptId"] isKindOfClass:NSString.class] ? [dictionary[@"attemptId"] copy] : nil;
        _eventId = [dictionary[@"eventId"] isKindOfClass:NSString.class] ? [dictionary[@"eventId"] copy] : nil;
        _stage = [dictionary[@"stage"] isKindOfClass:NSString.class] ? [dictionary[@"stage"] copy] : nil;
        _status = [dictionary[@"status"] isKindOfClass:NSString.class] ? [dictionary[@"status"] copy] : nil;
        _source = [dictionary[@"source"] isKindOfClass:NSString.class] ? [dictionary[@"source"] copy] : nil;
        _clockDomain = [dictionary[@"clockDomain"] isKindOfClass:NSString.class] ? [dictionary[@"clockDomain"] copy] : nil;
        _roomUUID = [dictionary[@"roomUUID"] isKindOfClass:NSString.class] ? [dictionary[@"roomUUID"] copy] : nil;
        _sdkVersion = [dictionary[@"sdkVersion"] isKindOfClass:NSString.class] ? [dictionary[@"sdkVersion"] copy] : nil;
        _appId = [dictionary[@"appId"] isKindOfClass:NSString.class] ? [dictionary[@"appId"] copy] : nil;
        _setupCause = [dictionary[@"setupCause"] isKindOfClass:NSString.class] ? [dictionary[@"setupCause"] copy] : nil;
        _initialSnapshotId = [dictionary[@"initialSnapshotId"] isKindOfClass:NSString.class] ? [dictionary[@"initialSnapshotId"] copy] : nil;
        _reasonCode = [dictionary[@"reasonCode"] isKindOfClass:NSString.class] ? [dictionary[@"reasonCode"] copy] : nil;
        _sourceEpochMs = [dictionary[@"sourceEpochMs"] doubleValue];
        _sourceMonoMs = [dictionary[@"sourceMonoMs"] doubleValue];
        _nativeReceivedMonoMs = NSProcessInfo.processInfo.systemUptime * 1000;
        _appGeneration = [dictionary[@"appGeneration"] isKindOfClass:NSNumber.class] ? dictionary[@"appGeneration"] : nil;
        _page = [dictionary[@"page"] isKindOfClass:NSNumber.class] ? dictionary[@"page"] : nil;
    }
    return self;
}
@end

@implementation WhitePreloadResult
- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    NSString *state = dictionary[@"state"], *message = dictionary[@"message"];
    if (![state isKindOfClass:NSString.class] || ![message isKindOfClass:NSString.class] ||
        !(([state isEqualToString:@"success"] && message.length == 0) ||
          ([state isEqualToString:@"warn"] && [message stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length > 0))) return nil;
    if ((self = [super init])) { _state = [state copy]; _message = [message copy]; }
    return self;
}
@end

@implementation WhiteBackgroundImageLoadEvent
- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    self = [super init];
    if (self) {
        _name = [dictionary[@"name"] isKindOfClass:NSString.class] ? dictionary[@"name"] : @"";
        _state = [dictionary[@"state"] isKindOfClass:NSString.class] ? dictionary[@"state"] : @"";
        _source = [dictionary[@"source"] isKindOfClass:NSString.class] ? dictionary[@"source"] : @"";
        _resourceId = [dictionary[@"resourceId"] isKindOfClass:NSString.class] ? dictionary[@"resourceId"] : @"";
        _resourceUrl = [dictionary[@"resourceUrl"] isKindOfClass:NSString.class] ? dictionary[@"resourceUrl"] : @"";
        _viewId = [dictionary[@"viewId"] isKindOfClass:NSString.class] ? dictionary[@"viewId"] : @"";
        _scenePath = [dictionary[@"scenePath"] isKindOfClass:NSString.class] ? dictionary[@"scenePath"] : @"";
    }
    return self;
}
@end

@implementation WhiteApplianceInitLoadingChangeEvent
- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    self = [super init];
    if (self) {
        _name = [dictionary[@"name"] isKindOfClass:NSString.class] ? dictionary[@"name"] : @"";
        _loading = [dictionary[@"loading"] boolValue];
        _phase = [dictionary[@"phase"] isKindOfClass:NSString.class] ? dictionary[@"phase"] : @"";
        _status = [dictionary[@"status"] isKindOfClass:NSString.class] ? dictionary[@"status"] : @"";
    }
    return self;
}
@end
#import "WhiteConsts.h"
#import "WhiteObject.h"
#import "WhiteRoomCallbacks.h"
#import "WhiteUnifiedPageState.h"
#if __has_include(<NTLBridge/NTLDWKWebView.h>)
#import <NTLBridge/NTLDWKWebView.h>
#else
#import "NTLDWKWebView.h"
#endif

@implementation WhiteCommonCallbacks
- (NSString *)initializationStateChange:(NSDictionary *)info {
    WhiteInitializationStateChangeEvent *event = [[WhiteInitializationStateChangeEvent alloc] initWithDictionary:info];
    if (event && [self.delegate respondsToSelector:@selector(onInitializationStateChange:)]) {
        @try { [self.delegate onInitializationStateChange:event]; }
        @catch (NSException *exception) { NSLog(@"WhiteSDK initialization callback failed"); }
    }
    return @"";
}


- (NSString *)unifiedPageStateChange:(NSDictionary *)info
{
    if ([self.roomDelegate respondsToSelector:@selector(onUnifiedPageStateChange:)]) {
        WhiteUnifiedPageStateChange *state = [WhiteUnifiedPageStateChange _white_yy_modelWithJSON:info];
        [self.roomDelegate onUnifiedPageStateChange:state];
    }
    return @"";
}

- (NSString *)logger:(NSDictionary *)log
{
    if ([self.delegate respondsToSelector:@selector(logger:)]) {
        [self.delegate logger:log];
    } else {
        NSLog(@"[White]: %@", log);
    }
    return @"";
}

- (NSString *)localLogStateChange:(NSDictionary *)state
{
    if ([self.delegate respondsToSelector:@selector(localLogStateChange:)]) {
        [self.delegate localLogStateChange:state];
    }
    return @"";
}

- (NSString *)throwError:(NSDictionary *)errInfo
{
    if ([self.delegate respondsToSelector:@selector(throwError:)]) {
        NSMutableDictionary *info = [errInfo mutableCopy];
        
        static NSString *kMessageKey = @"message";
        static NSString *kErrorKey = @"error";
        info[NSLocalizedDescriptionKey] = errInfo[kMessageKey];
        info[NSDebugDescriptionErrorKey] = errInfo[kErrorKey];
        info[kMessageKey] = nil;
        info[kErrorKey] = nil;
        
        NSError *error = [NSError errorWithDomain:WhiteConstErrorDomain code:NSIntegerMax userInfo:info];
        [self.delegate throwError:error];
    }
    return @"";
}

- (void)slideUrlInterrupter:(NSString *)url completionHandler:(JSCallback)completionHandler
{
    if ([self.slideDelegate respondsToSelector:@selector(slideUrlInterrupter:completionHandler:)]) {
        [self.slideDelegate slideUrlInterrupter:url completionHandler:^(NSString * _Nullable result) {
            completionHandler(result, YES);
        }];
    }
}

- (NSString *)slideOpenUrl:(NSString *)url
{
    if ([self.slideDelegate respondsToSelector:@selector(slideOpenUrl:)]) {
        [self.slideDelegate slideOpenUrl:url];
    }
    return @"";
}

- (NSString *)slideResourceMaxRetries:(NSDictionary *)info
{
    if ([self.slideDelegate respondsToSelector:@selector(onSlideResourceMaxRetries:error:)]) {
        NSString *url = info[@"url"] ?: @"";
        NSString *message = info[@"message"] ?: @"";
        NSString *jsStack = info[@"jsStack"] ?: @"";
        NSDictionary *userInfo = @{
            NSLocalizedDescriptionKey: message,
            NSDebugDescriptionErrorKey: jsStack
        };
        NSError *error = [NSError errorWithDomain:WhiteConstErrorDomain code:-70100 userInfo:userInfo];
        [self.slideDelegate onSlideResourceMaxRetries:url error:error];
    }
    return @"";
}

- (NSString *)slidePageStateChanged:(NSDictionary *)info
{
    if ([self.slideDelegate respondsToSelector:@selector(onSlidePageStateChanged:page:pageCount:)]) {
        NSString *appId = info[@"appId"] ?: @"";
        NSInteger page = [info[@"page"] integerValue];
        NSInteger pageCount = [info[@"pageCount"] integerValue];
        [self.slideDelegate onSlidePageStateChanged:appId page:page pageCount:pageCount];
    }
    return @"";
}

- (NSString *)urlInterrupter:(NSString *)url
{
    if ([self.delegate respondsToSelector:@selector(urlInterrupter:)]) {
        return [self.delegate urlInterrupter:url];
    }
    return url;
}

- (NSString *)onPPTMediaPlay:(NSDictionary *)dict
{
    if ([self.delegate respondsToSelector:@selector(pptMediaPlay)]) {
        [self.delegate pptMediaPlay];
    }
    return @"";
}


- (NSString *)onPPTMediaPause:(NSDictionary *)dict
{
    if ([self.delegate respondsToSelector:@selector(pptMediaPause)]) {
        [self.delegate pptMediaPause];
    }
    return @"";
}

- (NSString *)setupFail:(NSDictionary *)info
{
    if ([self.delegate respondsToSelector:@selector(sdkSetupFail:)]) {
        NSString *desc = info[@"message"] ? : @"";
        NSString *description = info[@"jsStack"] ? : @"";
        NSDictionary *userInfo = @{NSLocalizedDescriptionKey: desc, NSDebugDescriptionErrorKey: description};
        NSError *error = [NSError errorWithDomain:WhiteConstErrorDomain code:-400 userInfo:userInfo];
        [self.delegate sdkSetupFail:error];
    }
    
    return @"";
}

- (NSString *)postMessage:(NSString *)message
{
    NSData *data = [message dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (dict && [dict[@"name"] isEqualToString:@"pptImageLoadError"]) {
        NSString *name = dict[@"name"];
        NSString *notificationName = [NSString stringWithFormat:@"DynamicPpt-%@", name];
        [[NSNotificationCenter defaultCenter] postNotificationName:notificationName object:dict userInfo:dict];
    }
    if (dict && dict[@"shapeId"] && dict[@"mediaType"]) {
        NSString *name = dict[@"action"];
        NSString *notificationName = [NSString stringWithFormat:@"DynamicPpt-%@", name];
        [[NSNotificationCenter defaultCenter] postNotificationName:notificationName object:dict userInfo:dict];
    }
    if (dict && [dict[@"name"] isEqualToString:@"iframe"]) {
        NSString *name = dict[@"name"];
        /**
         必然存在 name: "iframe" 字段
         其他字段由 iframe 自行决定
        */
        [[NSNotificationCenter defaultCenter] postNotificationName:name object:self userInfo:dict];
    }
    if (dict && [dict[@"type"] isEqualToString:@"@slide/_report_log_"]) {
        [[NSNotificationCenter defaultCenter] postNotificationName:@"Slide-Log" object:nil userInfo:dict];
    }
    if (dict && [dict[@"type"] isEqualToString:@"@slide/_report_volume_"]) {
        [[NSNotificationCenter defaultCenter] postNotificationName:@"Slide-Volume" object:nil userInfo:dict];
    }
    if (dict && [dict[@"type"] isEqualToString:@"@slide/_error_"]) {
        WhiteSlideErrorType errorType = dict[@"errorType"];
        NSString* errorMsg = dict[@"errorMsg"];
        NSString* slideId = dict[@"slideId"];
        NSInteger slideIndex = -1;
        NSNumber* slideIndexNumber = dict[@"slideIndex"];
        if (slideIndexNumber && [slideIndexNumber isKindOfClass:[NSNumber class]]) {
            slideIndex = [slideIndexNumber integerValue];
        }
        if ([self.slideDelegate respondsToSelector:@selector(onSlideError:errorMessage:slideId:slideIndex:)]) {
            [self.slideDelegate onSlideError:errorType errorMessage:errorMsg slideId:slideId slideIndex:slideIndex];
            return @"";
        }
    }
    if ([dict[@"name"] isEqualToString:@"backgroundImageLoad"] &&
        [self.delegate respondsToSelector:@selector(onBackgroundImageLoad:)]) {
        @try {
            [self.delegate onBackgroundImageLoad:[[WhiteBackgroundImageLoadEvent alloc] initWithDictionary:dict]];
        } @catch (NSException *exception) {
            NSLog(@"WhiteSDK onBackgroundImageLoad callback failed: %@", exception);
        }
    }
    if ([dict[@"name"] isEqualToString:@"applianceInitLoadingChange"] &&
        [self.delegate respondsToSelector:@selector(onApplianceInitLoadingChange:)]) {
        @try {
            [self.delegate onApplianceInitLoadingChange:[[WhiteApplianceInitLoadingChangeEvent alloc] initWithDictionary:dict]];
        } @catch (NSException *exception) {
            NSLog(@"WhiteSDK onApplianceInitLoadingChange callback failed: %@", exception);
        }
    }
    if (dict && [self.delegate respondsToSelector:@selector(customMessage:)]) {
        [self.delegate customMessage:dict];
    }
    return @"";
}

@end
