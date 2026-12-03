//
//  WhiteSDK.m
//  Pods-white-ios-sdk_Example
//
//  Created by leavesster on 2018/8/11.
//

#import "WhiteSDK.h"
#import "WhiteSDK+Private.h"
#import "WhiteBoardView+Private.h"
#import "WhiteSdkConfiguration+Private.h"
#import "WhiteDisplayer+Private.h"
#import "WhiteConsts.h"
#import "WhiteWebViewInjection.h"

@implementation WhiteReloadBackgroundImageParams
@end

@implementation WhiteHasBackgroundImageParams
@end

@implementation WhiteReloadBackgroundImageResult
- (instancetype)initWithDictionary:(NSDictionary *)dictionary
{
    self = [super init];
    if (self) {
        _accepted = [dictionary[@"accepted"] boolValue];
        _reloadedCount = [dictionary[@"reloadedCount"] integerValue];
        _reason = [dictionary[@"reason"] isKindOfClass:NSString.class] ? dictionary[@"reason"] : nil;
    }
    return self;
}
@end

@interface WhiteSDK()

@property (nonatomic, strong) WhitePreloadResult *preloadResult;
@property (nonatomic, copy) NSString *preloadDocument;
@property (nonatomic, assign) NSUInteger preloadRevision;
@property (nonatomic, assign) BOOL preloadObserved, preloadDelivered;

@property (nonatomic, strong, readwrite) WhiteAudioMixerBridge *audioMixer;
@property (nonatomic, strong, readwrite) WhiteAudioEffectMixerBridge *effectMixer;
@property (nonatomic, strong, readwrite) WhiteAudioPcmDataBrige *pcmBridge;

@property (nonatomic, copy) NSString *requestingSlideLogSessionId;
@property (nonatomic, copy) NSString *slideLogPath;
@property (nonatomic, copy) NSFileHandle *slideLogFileHandler;
@property (nonatomic, copy) void(^requestLogHandler)(BOOL success, NSError *error);
@property (nonatomic, copy) void(^requestSlideVolumeHandler)(CGFloat volume, NSError *error);

@end

@implementation WhiteSDK

+ (NSString *)version
{
    return @"3.0.0-beta.0";
}

- (instancetype)initWithWhiteBoardView:(WhiteBoardView *)boardView config:(WhiteSdkConfiguration *)config commonCallbackDelegate:(nullable id<WhiteCommonCallbackDelegate>)callback audioMixerBridgeDelegate:(nullable id<WhiteAudioMixerBridgeDelegate>)mixer effectMixerBridgeDelegate:(nullable id<WhiteAudioEffectMixerBridgeDelegate>)effectMixer pcmDataDelegate:(nullable id<WhiteAudioPcmDataDelegate>)pcmDataDelegate {
    self = [super init];
    if (self) {
        if (![boardView whiteClaimSdk]) return nil;
        _bridge = boardView;
        _config = config;
        _commonCallbackDelegate = callback;
        if ([boardView whiteCanConfigureCallbacks]) [self whiteBindCommonCallback];
        if ([mixer conformsToProtocol:@protocol(WhiteAudioMixerBridgeDelegate)]) {
            config.enableRtcIntercept = YES;
            _audioMixer = [[WhiteAudioMixerBridge alloc] initWithBridge:boardView delegate:mixer];
            [self.bridge addJavascriptObject:_audioMixer namespace:@"rtc"];
        }
        if ([effectMixer conformsToProtocol:@protocol(WhiteAudioEffectMixerBridgeDelegate)]) {
            config.enableRtcAudioEffectIntercept = YES;
            _effectMixer = [[WhiteAudioEffectMixerBridge alloc] initWithBridge:boardView delegate:effectMixer];
            [self.bridge addJavascriptObject:_effectMixer namespace:@"rtc"];
        }
        if ([pcmDataDelegate conformsToProtocol:@protocol(WhiteAudioPcmDataDelegate)]) {
            config.enablePcmDataCallback = YES;
            _pcmBridge = [[WhiteAudioPcmDataBrige alloc] initWithBridge:boardView delegate:pcmDataDelegate];
            [self.bridge addJavascriptObject:_pcmBridge namespace:@"pcm"];
        }
        [self setupWebSdk];
    }
    return self;
}

- (instancetype)initWithWhiteBoardView:(WhiteBoardView *)boardView config:(WhiteSdkConfiguration *)config commonCallbackDelegate:(id<WhiteCommonCallbackDelegate>)callback  pcmDataDelegate:(id<WhiteAudioPcmDataDelegate>)pcmDataDelegate {
    return [self initWithWhiteBoardView:boardView config:config commonCallbackDelegate:callback audioMixerBridgeDelegate:nil effectMixerBridgeDelegate:nil pcmDataDelegate:pcmDataDelegate];
}

- (instancetype)initWithWhiteBoardView:(WhiteBoardView *)boardView config:(WhiteSdkConfiguration *)config commonCallbackDelegate:(nullable id<WhiteCommonCallbackDelegate>)callback effectMixerBridgeDelegate:(nullable id<WhiteAudioEffectMixerBridgeDelegate>)effectMixer {
    return [self initWithWhiteBoardView:boardView config:config commonCallbackDelegate:callback audioMixerBridgeDelegate:nil effectMixerBridgeDelegate:effectMixer pcmDataDelegate:nil];
}

- (instancetype)initWithWhiteBoardView:(WhiteBoardView *)boardView config:(WhiteSdkConfiguration *)config commonCallbackDelegate:(nullable id<WhiteCommonCallbackDelegate>)callback audioMixerBridgeDelegate:(nullable id<WhiteAudioMixerBridgeDelegate>)mixer
{
    return [self initWithWhiteBoardView:boardView config:config commonCallbackDelegate:callback audioMixerBridgeDelegate:mixer effectMixerBridgeDelegate:nil pcmDataDelegate:nil];
}

- (instancetype)initWithWhiteBoardView:(WhiteBoardView *)boardView config:(WhiteSdkConfiguration *)config commonCallbackDelegate:(nullable id<WhiteCommonCallbackDelegate>)callback
{
    self = [self initWithWhiteBoardView:boardView config:config commonCallbackDelegate:callback audioMixerBridgeDelegate:nil effectMixerBridgeDelegate:nil pcmDataDelegate:nil];
    return self;
}

- (instancetype)initWithWhiteBoardView:(WhiteBoardView *)boardView config:(WhiteSdkConfiguration *)config
{
    return [self initWithWhiteBoardView:boardView config:config commonCallbackDelegate:nil];
}

+ (void)prepareWhiteConnectionForAppId:(NSString *)appId region:(WhiteRegionKey)region expireSeconds:(NSNumber * _Nullable)expireSeconds attachingSuperView:(UIView * _Nullable)superView
{
    expireSeconds = expireSeconds ? expireSeconds : @(3600 * 12); // Default is 12 hours.
    float expire = [expireSeconds floatValue] * 1000;
    WhiteBoardView *foo = [[WhiteBoardView alloc] init];
    foo.alpha = 0;
    [foo setHidden:YES];
    superView = superView ? superView : UIApplication.sharedApplication.keyWindow;
    [superView addSubview:foo];
    NSDictionary *params = @{@"appId": appId, @"region": region, @"expire": @(expire)};
    [foo callHandler:@"sdk.prepareWhiteConnection" arguments:@[params] completionHandler:^(id  _Nullable value) {
        [foo removeFromSuperview];
    }];
}

- (void)dealloc
{
    if (self.config.useWebKeyboardInjection) {
        [WhiteWebViewInjection allowDisplayingKeyboardWithoutUserAction:FALSE];
    }
}

- (void)leaveRoomWithCompletionHandler:(void (^)(NSError * _Nullable))completion {
    [self.bridge whiteLeaveRoom:completion];
}

#pragma mark - 字体

- (void)setupFontFaces:(NSArray <WhiteFontFace *>*)fontFaces
{
    [self.bridge callHandler:@"sdk.updateNativeFontFaceCSS" arguments:@[fontFaces]];
}

- (void)loadFontFaces:(NSArray <WhiteFontFace *>*)fontFaces completionHandler:(void (^)(BOOL success, WhiteFontFace *fontFace, NSError * _Nullable error))completionHandler;
{
    [self.bridge callHandler:@"sdk.asyncInsertFontFaces" arguments:@[fontFaces] completionHandler:^(NSDictionary * _Nullable value) {
        if (completionHandler) {
            NSDictionary *info = value;
            BOOL success = [info[@"success"] boolValue];
            WhiteFontFace *fontFace = [WhiteFontFace _white_yy_modelWithJSON:info[@"fontFace"]];
            if (success) {
                completionHandler(YES, fontFace, nil);
            } else {
                NSError *error = [NSError errorWithDomain:WhiteConstErrorDomain code:-400 userInfo:info[@"fontFace"]];
                completionHandler(NO, fontFace, error);
            }
        }
    }];
}

- (void)updateTextFont:(NSArray <NSString *>*)fonts;
{
    [self.bridge callHandler:@"sdk.updateNativeTextareaFont" arguments:@[fonts]];
}

#pragma mark - 自定义App

- (void)registerAppWithParams:(WhiteRegisterAppParams *)params completionHandler:(void (^)(NSError * _Nullable))completionHandler
{
    [self.bridge callHandler:@"sdk.registerApp" arguments:@[params] completionHandler:^(id  _Nullable value) {
        if (completionHandler) {
            if (!value) {
                completionHandler(nil);
                return;
            }
            NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSDictionary *error = dict[@"__error"];
            if (error) {
                NSString *desc = error[@"message"] ? : @"";
                NSString *description = error[@"jsStack"] ? : @"";
                NSDictionary *userInfo = @{NSLocalizedDescriptionKey: desc, NSDebugDescriptionErrorKey: description};
                completionHandler([NSError errorWithDomain:WhiteConstErrorDomain code:-101 userInfo:userInfo]);
            } else {
                completionHandler(nil);
            }
        }
    }];
}

#pragma mark - Private
- (void)setupWebSdk
{
    self.initializationConfiguration = [NSJSONSerialization JSONObjectWithData:[self.config.jsonString dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
    if (self.config.useWebKeyboardInjection) {
        [WhiteWebViewInjection allowDisplayingKeyboardWithoutUserAction:TRUE];
    }
    if ([self.config.loggerOptions[@"printLevelMask"] isEqualToString:WhiteSDKLoggerOptionLevelDebug]) {
        [self.bridge setDebugViewStateLoggingEnabled:YES];
        [self.bridge observeWKWebViewConsole];
    }
    if ([self.bridge whiteCanConfigureCallbacks]) {
        __weak typeof(self) weakSelf = self;
        [self.bridge whiteConfigureConfiguration:self.initializationConfiguration completion:^(NSError *error) {
            if (!error) [weakSelf whiteObservePreload];
        }];
    }
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onSlideLogNotification:) name:@"Slide-Log" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onSlideVolumeNotification:) name:@"Slide-Volume" object:nil];
}

- (void)prepareWithCompletionHandler:(void (^)(NSError *))completion {
    [self prepareWithTimeout:15 completionHandler:completion];
}
- (void)prepareWithTimeout:(NSTimeInterval)timeout completionHandler:(void (^)(NSError *))completion {
    WhiteBoardView *view = self.bridge;
    if (!view) {
        if (completion) completion([NSError errorWithDomain:@"WhiteLifecycle" code:-1100 userInfo:@{NSLocalizedDescriptionKey:@"HostInvalid"}]);
        return;
    }
    __weak typeof(self) weakSelf = self;
    [view whitePrepareConfiguration:self.initializationConfiguration timeout:timeout completion:^(NSError *error) {
        if (!error) [weakSelf whiteObservePreload];
        if (completion) completion(error);
    }];
}
- (void)cancelPreparation { [self.bridge whiteCancelPreparation]; }
- (NSDictionary *)preparationInfo { return [self.bridge whitePreparationInfo:self.initializationConfiguration] ?: @{@"ready":@NO}; }

#pragma mark - PPT Volume
- (void)getSlideVolumeWithCompletionHandler:(void (^)(CGFloat, NSError * _Nonnull))completionHandler
{
    self.requestSlideVolumeHandler = completionHandler;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        [weakSelf.bridge evaluateJavaScript:@"window.postMessage({type: \"@slide/_get_volume_\"}, '*');" completionHandler:^(id _Nullable result, NSError * _Nullable error) {
            if (error) {
                completionHandler(0, error);
                weakSelf.requestSlideVolumeHandler = nil;
                return;
            }
        }];
    });
}

- (void)recoverSlide:(NSString *)slideId slideIndex:(NSInteger)slideIndex {
    NSString *js = [NSString stringWithFormat:@"window.postMessage({type: '@slide/_recover_', recoverBy: 'renderOtherPage', slideId: '%@', payload: { slideIndex: %ld }}, '*');", slideId, slideIndex];
    [self.bridge evaluateJavaScript:js completionHandler:nil];
}

- (void)recoverSlide:(NSString *)slideId
{
    NSString *js = [NSString stringWithFormat:@"window.postMessage({type: '@slide/_recover_', recoverBy: 'reloadCurrentPage', slideId: '%@', payload: {}}, '*');", slideId];
    [self.bridge evaluateJavaScript:js completionHandler:nil];
}

- (void)updateSlideVolume:(CGFloat)volume
{
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        [weakSelf.bridge evaluateJavaScript:[NSString stringWithFormat:@"window.postMessage ({'type': \"@slide/_update_volume_\", 'volume': %f}, '*')", volume] completionHandler:nil];
    });
}

#pragma mark - CommonCallback
- (void)whiteObservePreload {
    NSDictionary *config = self.initializationConfiguration;
    BOOL optional = [config[@"enableModelPreload"] isEqual:@YES] ||
        [config[@"dynamicConfig"] isKindOfClass:NSDictionary.class] ||
        ([config[@"preloadBuiltinApps"] isKindOfClass:NSArray.class] && [config[@"preloadBuiltinApps"] count] > 0) ||
        ([config[@"enableAppliancePlugin"] isEqual:@YES] && [config[@"enablePreLoadAppliancePlugin"] isEqual:@YES]);
    if (!optional) return;
    if (self.preloadObserved || ![self.preparationInfo[@"ready"] boolValue] || self.bridge.whiteCallbackOwner != self) return;
    self.preloadObserved = YES;
    self.preloadRevision = [self.bridge whitePreparationRevision];
    self.preloadDocument = self.preparationInfo[@"documentId"];
    __weak typeof(self) weakSelf = self;
    [self.bridge callHandler:@"sdk.observePreload" arguments:@[self.initializationConfiguration] completionHandler:^(id value) {
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) sdk = weakSelf;
            if (!sdk || ![value isKindOfClass:NSString.class]) return;
            NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *payload = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (![payload isKindOfClass:NSDictionary.class]) return;
            sdk.preloadResult = [[WhitePreloadResult alloc] initWithDictionary:payload];
            [sdk whiteDeliverPreloadResult];
        });
    }];
}
- (void)whiteDeliverPreloadResult {
    if (self.preloadDelivered || !self.preloadResult || !self.bridge || self.bridge.whiteCallbackOwner != self ||
        [self.bridge whitePreparationRevision] != self.preloadRevision || ![self.preparationInfo[@"ready"] boolValue] ||
        ![self.preloadDocument isEqual:self.preparationInfo[@"documentId"]] ||
        ![self.commonCallbackDelegate respondsToSelector:@selector(onPreloadStateChange:)]) return;
    self.preloadDelivered = YES;
    @try { [self.commonCallbackDelegate onPreloadStateChange:self.preloadResult]; }
    @catch (NSException *exception) { NSLog(@"[White] onPreloadStateChange callback failed"); }
}
- (void)setCommonCallbackDelegate:(nullable id<WhiteCommonCallbackDelegate>)callbackDelegate
{
    _commonCallbackDelegate = callbackDelegate;
    if (self.bridge.whiteCallbackOwner == self) self.bridge.commonCallbacks.delegate = callbackDelegate;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf whiteDeliverPreloadResult]; });
}

- (void)whiteBindCommonCallback
{
    self.bridge.whiteCallbackOwner = self;
    self.bridge.commonCallbacks.delegate = self.commonCallbackDelegate;
}

#pragma mark - SlideCallback
- (void)setSlideDelegate:(nullable id<WhiteSlideDelegate>)slideDelegate
{
    self.bridge.commonCallbacks.slideDelegate = slideDelegate;
}

#pragma mark - Slide 日志
- (void)requestSlideLogToFilePath:(NSString *)path result:(void(^)(BOOL success, NSError *error))result
{
    NSFileManager *manager = [NSFileManager defaultManager];
    BOOL fileExist = [manager fileExistsAtPath:path];
    if (!fileExist) {
        [manager createFileAtPath:path contents:nil attributes:nil];
    }
    NSString *sessionId = [NSString stringWithFormat:@"%d", [self.requestingSlideLogSessionId intValue] + 1];
    self.requestingSlideLogSessionId = sessionId;
    self.requestLogHandler = result;
    self.slideLogPath = path;
    self.slideLogFileHandler = [NSFileHandle fileHandleForWritingAtPath:path];
    NSString *logJs = [NSString stringWithFormat:@"window.postMessage({type: '@slide/_request_log_', sessionId: '%@'}, '*')", sessionId];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        [weakSelf.bridge evaluateJavaScript:logJs completionHandler:^(id _Nullable value, NSError * _Nullable error) {
            if (error) {
                result(NO, error);
                [weakSelf cleanSlideLogResource];
            }
        }];
    });
}

- (void)cleanSlideLogResource
{
    [self.slideLogFileHandler closeFile];
    self.slideLogPath = @"";
    self.requestingSlideLogSessionId = @"";
    self.requestLogHandler = nil;
    self.slideLogFileHandler = nil;
}

- (void)onSlideVolumeNotification:(NSNotification *)notification
{
    if (!self.requestSlideVolumeHandler) {
        return;
    }
    NSDictionary *userInfo = notification.userInfo;
    if (userInfo[@"volume"]) {
        CGFloat volume = [userInfo[@"volume"] floatValue];
        self.requestSlideVolumeHandler(volume, nil);
        return;
    }
    NSError *error = [NSError errorWithDomain:WhiteConstErrorDomain code:-70000 userInfo:userInfo];
    self.requestSlideVolumeHandler(0, error);
}

- (void)onSlideLogNotification:(NSNotification *)notification
{
    NSDictionary *userInfo = notification.userInfo;
    if (!userInfo) { return; }
    if (![userInfo[@"sessionId"] isEqualToString:self.requestingSlideLogSessionId]) { return; }
    NSString *log = userInfo[@"log"];
    [self.slideLogFileHandler seekToEndOfFile];
    NSData *data = [log dataUsingEncoding:NSUTF8StringEncoding];
    [self.slideLogFileHandler writeData:data];
    
    int index = [userInfo[@"index"] intValue];
    int total = [userInfo[@"total"] intValue];
    if (total == index) {
        self.requestLogHandler(YES, nil);
        [self cleanSlideLogResource];
    }
}

#pragma mark - LocalLog
- (void)getLocalLogStateWithCompletionHandler:(WhiteLocalLogCompletionHandler)completionHandler
{
    [self callLocalLogMethod:@"sdk.getLocalLogState" completionHandler:completionHandler];
}

- (void)collectLocalLogsWithCompletionHandler:(WhiteLocalLogCompletionHandler)completionHandler
{
    [self callLocalLogMethod:@"sdk.collectLocalLogs" completionHandler:completionHandler];
}

- (void)flushLocalLogsWithCompletionHandler:(WhiteLocalLogCompletionHandler)completionHandler
{
    [self callLocalLogMethod:@"sdk.flushLocalLogs" completionHandler:completionHandler];
}

- (void)uploadLocalLogsWithCompletionHandler:(WhiteLocalLogCompletionHandler)completionHandler
{
    [self callLocalLogMethod:@"sdk.uploadLocalLogs" completionHandler:completionHandler];
}

- (void)reloadBackgroundImage:(WhiteReloadBackgroundImageParams *)params
            completionHandler:(WhiteReloadBackgroundImageCompletionHandler)completionHandler
{
    [self.bridge callHandler:@"sdk.reloadBackgroundImage" arguments:@[params] completionHandler:^(id value) {
        NSDictionary *dict = nil;
        if ([value isKindOfClass:NSDictionary.class]) {
            dict = value;
        } else if ([value isKindOfClass:NSString.class]) {
            NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
            id object = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            dict = [object isKindOfClass:NSDictionary.class] ? object : nil;
        }
        NSDictionary *errorInfo = dict[@"__error"];
        if (!dict || [errorInfo isKindOfClass:NSDictionary.class]) {
            NSString *message = errorInfo[@"message"] ?: @"Invalid reloadBackgroundImage response";
            NSError *error = [NSError errorWithDomain:WhiteConstErrorDomain
                                                  code:-400
                                              userInfo:@{NSLocalizedDescriptionKey: message}];
            if (completionHandler) completionHandler(nil, error);
            return;
        }
        if (completionHandler) {
            completionHandler([[WhiteReloadBackgroundImageResult alloc] initWithDictionary:dict], nil);
        }
    }];
}

- (void)hasBackgroundImage:(WhiteHasBackgroundImageParams *)params
         completionHandler:(WhiteHasBackgroundImageCompletionHandler)completionHandler
{
    [self.bridge callHandler:@"sdk.hasBackgroundImage" arguments:@[params] completionHandler:^(id value) {
        if ([value isKindOfClass:NSNumber.class]) {
            if (completionHandler) completionHandler([value boolValue], nil);
            return;
        }

        NSDictionary *dict = nil;
        if ([value isKindOfClass:NSDictionary.class]) {
            dict = value;
        } else if ([value isKindOfClass:NSString.class]) {
            NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
            id object = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            dict = [object isKindOfClass:NSDictionary.class] ? object : nil;
        }
        NSDictionary *errorInfo = [dict[@"__error"] isKindOfClass:NSDictionary.class]
            ? dict[@"__error"]
            : nil;
        NSString *message = errorInfo[@"message"] ?: @"Invalid hasBackgroundImage response";
        NSError *error = [NSError errorWithDomain:WhiteConstErrorDomain
                                              code:-400
                                          userInfo:@{NSLocalizedDescriptionKey: message}];
        if (completionHandler) completionHandler(NO, error);
    }];
}

- (void)callLocalLogMethod:(NSString *)method completionHandler:(WhiteLocalLogCompletionHandler)completionHandler
{
    [self.bridge callHandler:method arguments:nil completionHandler:^(id  _Nullable value) {
        [self handleLocalLogBridgeValue:value completionHandler:completionHandler];
    }];
}

- (void)handleLocalLogBridgeValue:(id)value completionHandler:(WhiteLocalLogCompletionHandler)completionHandler
{
    if (!completionHandler) {
        return;
    }
    NSDictionary *dict = nil;
    if ([value isKindOfClass:[NSDictionary class]]) {
        dict = value;
    } else if ([value isKindOfClass:[NSString class]]) {
        NSData *data = [(NSString *)value dataUsingEncoding:NSUTF8StringEncoding];
        id object = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        if ([object isKindOfClass:[NSDictionary class]]) {
            dict = object;
        }
    }

    if (!dict) {
        NSDictionary *userInfo = @{NSLocalizedDescriptionKey: @"Invalid local log bridge response"};
        completionHandler(nil, [NSError errorWithDomain:WhiteConstErrorDomain code:-400 userInfo:userInfo]);
        return;
    }

    NSDictionary *errorInfo = dict[@"__error"];
    if ([errorInfo isKindOfClass:[NSDictionary class]]) {
        NSString *message = errorInfo[@"message"] ?: @"Local log bridge error";
        NSString *jsStack = errorInfo[@"jsStack"] ?: errorInfo[@"stack"] ?: @"";
        NSDictionary *userInfo = @{
            NSLocalizedDescriptionKey: message,
            NSDebugDescriptionErrorKey: jsStack
        };
        completionHandler(nil, [NSError errorWithDomain:WhiteConstErrorDomain code:-400 userInfo:userInfo]);
        return;
    }

    completionHandler(dict, nil);
}

- (void)setParameters:(NSDictionary *)parameters
{
    [self.bridge callHandler:@"sdk.setParameters" arguments:@[parameters]];
}

@end
