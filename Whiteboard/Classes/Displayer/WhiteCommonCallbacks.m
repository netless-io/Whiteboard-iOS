//
//  WhiteBaseCallbacks.m
//  WhiteSDK
//
//  Created by yleaf on 2019/3/1.
//

#import "WhiteCommonCallbacks.h"
#import <math.h>

static NSString *WhiteSlideAppId(id value)
{
    if (![value isKindOfClass:NSString.class] ||
        ![value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length) {
        return nil;
    }
    return value;
}

static NSInteger WhiteSlideIndex(id value)
{
    if (![value isKindOfClass:NSNumber.class] ||
        CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID()) return -1;
    double index = [value doubleValue];
    return index >= 0 && index <= INT32_MAX && index == floor(index) ? (NSInteger)index : -1;
}

@implementation WhiteRoomInitializationProgressEvent
- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    if (![dictionary isKindOfClass:NSDictionary.class] ||
        ![dictionary[@"roomUUID"] isKindOfClass:NSString.class] || ![dictionary[@"roomUUID"] length] ||
        ![@[@"joinRoom", @"windowManagerMount", @"appliancePluginInit", @"slideInit"] containsObject:dictionary[@"stage"]] ||
        ![@[@"start", @"success", @"error"] containsObject:dictionary[@"status"]] ||
        ([dictionary[@"status"] isEqual:@"start"] && ![dictionary[@"stage"] isEqual:@"joinRoom"])) return nil;
    for (NSString *key in @[@"timestamp", @"elapsedMs", @"nativeElapsedMs"]) {
        id value = dictionary[key];
        if (![value isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID() ||
            !isfinite([value doubleValue])) return nil;
    }
    if ([dictionary[@"elapsedMs"] doubleValue] < 0 ||
        [dictionary[@"nativeElapsedMs"] doubleValue] < [dictionary[@"elapsedMs"] doubleValue]) return nil;
    if ((self = [super init])) {
        _roomUUID = [dictionary[@"roomUUID"] copy];
        _stage = [dictionary[@"stage"] copy];
        _status = [dictionary[@"status"] copy];
        _timestamp = [dictionary[@"timestamp"] doubleValue];
        _elapsedMs = [dictionary[@"elapsedMs"] doubleValue];
        _nativeElapsedMs = [dictionary[@"nativeElapsedMs"] doubleValue];
        _appId = [dictionary[@"appId"] isKindOfClass:NSString.class] ? [dictionary[@"appId"] copy] : nil;
        _setupCause = [dictionary[@"setupCause"] isKindOfClass:NSString.class] ? [dictionary[@"setupCause"] copy] : nil;
        _initialSnapshotId = [dictionary[@"initialSnapshotId"] isKindOfClass:NSString.class] ? [dictionary[@"initialSnapshotId"] copy] : nil;
        _reasonCode = [dictionary[@"reasonCode"] isKindOfClass:NSString.class] ? [dictionary[@"reasonCode"] copy] : nil;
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
- (NSString *)roomInitializationProgress:(NSDictionary *)info {
    WhiteRoomInitializationProgressEvent *event = [[WhiteRoomInitializationProgressEvent alloc] initWithDictionary:info];
    if (event && [self.delegate respondsToSelector:@selector(onRoomInitializationProgress:)]) {
        @try { [self.delegate onRoomInitializationProgress:event]; }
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
    id<WhiteSlideDelegate> delegate = self.slideDelegate;
    BOOL hasContextCallback = [delegate respondsToSelector:@selector(onSlideResourceMaxRetries:error:appId:slideId:pageIndex:isPreload:)];
    if (!hasContextCallback && ![delegate respondsToSelector:@selector(onSlideResourceMaxRetries:error:)]) return @"";
    NSString *url = [info[@"url"] isKindOfClass:NSString.class] ? info[@"url"] : @"";
    NSString *message = [info[@"message"] isKindOfClass:NSString.class] ? info[@"message"] : @"";
    NSString *jsStack = [info[@"jsStack"] isKindOfClass:NSString.class] ? info[@"jsStack"] : @"";
    NSError *error = [NSError errorWithDomain:WhiteConstErrorDomain code:-70100 userInfo:@{
        NSLocalizedDescriptionKey: message,
        NSDebugDescriptionErrorKey: jsStack
    }];
    if (hasContextCallback) {
        NSString *appId = [info[@"appId"] isKindOfClass:NSString.class] ? info[@"appId"] : nil;
        NSString *slideId = [info[@"slideId"] isKindOfClass:NSString.class] ? info[@"slideId"] : nil;
        NSNumber *pageIndex = nil;
        id page = info[@"pageIndex"];
        if ([page isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)page) != CFBooleanGetTypeID()) {
            double value = [page doubleValue];
            if (value >= 1 && value <= INT32_MAX && value == floor(value)) pageIndex = page;
        }
        id preload = info[@"isPreload"];
        NSNumber *isPreload = [preload isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)preload) == CFBooleanGetTypeID() ? preload : nil;
        [delegate onSlideResourceMaxRetries:url error:error appId:appId slideId:slideId pageIndex:pageIndex isPreload:isPreload];
    } else {
        [delegate onSlideResourceMaxRetries:url error:error];
    }
    return @"";
}

- (NSString *)slideRenderStart:(NSDictionary *)info
{
    [self dispatchSlideRender:info started:YES];
    return @"";
}

- (NSString *)slideRenderEnd:(NSDictionary *)info
{
    [self dispatchSlideRender:info started:NO];
    return @"";
}

- (void)dispatchSlideRender:(NSDictionary *)info started:(BOOL)started
{
    if (![info isKindOfClass:NSDictionary.class]) return;
    NSString *appId = WhiteSlideAppId(info[@"appId"]);
    NSInteger pageIndex = WhiteSlideIndex(info[@"pageIndex"]);
    if (appId == nil || pageIndex < 1) return;
    id<WhiteSlideDelegate> delegate = self.slideDelegate;
    if (started && [delegate respondsToSelector:@selector(onSlideRenderStart:pageIndex:)]) {
        [delegate onSlideRenderStart:appId pageIndex:pageIndex];
    } else if (!started && [delegate respondsToSelector:@selector(onSlideRenderEnd:pageIndex:)]) {
        [delegate onSlideRenderEnd:appId pageIndex:pageIndex];
    }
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
        id rawErrorType = dict[@"errorType"];
        NSArray<WhiteSlideErrorType> *knownTypes = @[WhiteSlideErrorTypeResourceError,
            WhiteSlideErrorTypeRuntimeError, WhiteSlideErrorTypeRuntimeWarn, WhiteSlideErrorTypeCanvasCrash];
        WhiteSlideErrorType errorType = [rawErrorType isKindOfClass:NSString.class] && [knownTypes containsObject:rawErrorType]
            ? rawErrorType : WhiteSlideErrorTypeCanvasUnknown;
        id rawErrorMsg = dict[@"errorMsg"];
        id rawSlideId = dict[@"slideId"];
        NSString *errorMsg = [rawErrorMsg isKindOfClass:NSString.class] ? rawErrorMsg : @"";
        NSString *slideId = [rawSlideId isKindOfClass:NSString.class] ? rawSlideId : @"";
        NSInteger slideIndex = WhiteSlideIndex(dict[@"slideIndex"]);
        id<WhiteSlideDelegate> delegate = self.slideDelegate;
        if ([delegate respondsToSelector:@selector(onSlideError:errorMessage:slideId:slideIndex:appId:)]) {
            [delegate onSlideError:errorType errorMessage:errorMsg slideId:slideId slideIndex:slideIndex
                             appId:WhiteSlideAppId(dict[@"appId"])];
            return @"";
        }
        if ([delegate respondsToSelector:@selector(onSlideError:errorMessage:slideId:slideIndex:)]) {
            [delegate onSlideError:errorType errorMessage:errorMsg slideId:slideId slideIndex:slideIndex];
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
