//
//  WhiteBroadView.m
//  WhiteSDK
//
//  Created by leavesster on 2018/8/15.
//

#import "WhiteBoardView.h"
#import "WhiteBoardView+Private.h"
#import "WhiteObject.h"
#import "WhiteCommonCallbacks.h"
#import "WhiteCallBridgeCommand.h"
#import "BridgeCallRecorder.h"
#import "WhiteboardResourceLoader.h"

#ifndef dispatch_main_async_safe
#define dispatch_main_async_safe(block)\
    if (dispatch_queue_get_label(DISPATCH_CURRENT_QUEUE_LABEL) == dispatch_queue_get_label(dispatch_get_main_queue())) {\
        block();\
    } else {\
        dispatch_async(dispatch_get_main_queue(), block);\
    }
#endif

static NSError *WhiteLifecycleError(NSString *message);
static NSDictionary *WhiteSlideSyncRecoveryInvalidated(void) {
    return @{@"__error": @{@"code": @"SLIDE_SYNC_RECOVERY_INSTANCE_INVALIDATED",
                           @"message": @"Slide recovery host is no longer available"}};
}

@interface WebConsoleInteruptScriptHandler: NSObject<WKScriptMessageHandler>
@property (nonatomic, copy) void (^handler)(WKScriptMessage *message);
@end

@implementation WebConsoleInteruptScriptHandler

- (void)userContentController:(WKUserContentController *)userContentController didReceiveScriptMessage:(WKScriptMessage *)message {
    if (self.handler) {
        self.handler(message);
    }
}

@end

@interface NTLDWKWebView (WhiteLifecycleIncoming)
- (NSString *)call:(NSString *)method :(NSString *)arguments;
- (void)resetCallInfoList;
@end

@interface WhiteScopedBridge : NSProxy
@property (nonatomic, weak) WhiteBoardView *target;
@property (nonatomic, strong) NSNumber *generation;
@end

@interface WhiteReplacement : NSObject
@property (nonatomic, weak) WhiteBoardView *host;
@property (nonatomic, copy) NSString *identity;
@property (nonatomic, copy) void (^start)(NSNumber *);
@property (nonatomic, strong) NSNumber *generation;
@property (nonatomic, copy) void (^failure)(NSError *);
@property (nonatomic) BOOL waiting;
@end
@implementation WhiteReplacement
@end

static NSMapTable<NSString *, WhiteBoardView *> *WhiteOwners(void) {
    static NSMapTable *owners; static dispatch_once_t once;
    dispatch_once(&once, ^{ owners = [NSMapTable strongToWeakObjectsMapTable]; });
    // Weak values must not leave an ever-growing set of dead identity keys.
    for (NSString *key in owners.keyEnumerator.allObjects) {
        if (![owners objectForKey:key]) [owners removeObjectForKey:key];
    }
    return owners;
}
static NSMutableDictionary<NSString *, WhiteReplacement *> *WhiteReplacements(void) {
    static NSMutableDictionary *requests; static dispatch_once_t once;
    dispatch_once(&once, ^{ requests = [NSMutableDictionary dictionary]; }); return requests;
}

@interface WhiteBoardView ()

@property (nonatomic, strong) BridgeCallRecorder* recorder;
@property (nonatomic) BOOL whiteSdkClaimed;
@property (nonatomic) BOOL whiteInvalid;
@property (nonatomic) BOOL whiteDestroyed;
@property (nonatomic) BOOL whiteNavigationInvalid;
@property (nonatomic) NSUInteger whiteDocumentEpoch;
@property (nonatomic, copy) NSString *whiteRetiredDocument;
@property (nonatomic, copy) NSString *whiteRecoveryToken;
@property (nonatomic) NSTimeInterval whiteRecoveryDeadline;
@property (nonatomic, copy) NSString *whiteDocument;
@property (nonatomic) BOOL whiteSupportsIllusionQueueLength;
@property (nonatomic, copy) NSString *whiteState;
@property (nonatomic, strong) NSNumber *whiteGeneration;
@property (nonatomic, copy) void (^whitePending)(NSError *);
@property (nonatomic, strong) NSMutableArray *whiteReady;
@property (nonatomic, strong) NSMutableArray *whiteCloseCallbacks;
@property (nonatomic, copy) void (^whiteRoomCloseResult)(NSError *);
@property (nonatomic, strong) NSMutableDictionary<NSString *, id> *whiteSlideSyncRecoveries;
@property (nonatomic, strong) NSError *whiteCloseError;
@property (nonatomic) BOOL whiteCloseCompleted;
@property (nonatomic) NSUInteger whiteCloseAttempt;
@property (nonatomic, copy) NSArray *whiteSdkInitArgs;
@property (nonatomic, strong) WhiteReplacement *whiteReplacement;
@property (nonatomic, copy) NSString *whiteIdentity;
@property (nonatomic, copy) NSString *whiteViewId;
@property (nonatomic, copy) NSDictionary *whitePreparationConfiguration;
@property (nonatomic, strong) NSMutableArray *whitePreparationWaiters;
@property (nonatomic) NSUInteger whitePreparationEpoch;
@property (nonatomic) NSUInteger whiteSetupCount;
@property (nonatomic) BOOL whitePrepared;
@property (nonatomic) NSTimeInterval whitePreparationStarted;
@property (nonatomic) NSTimeInterval whitePreparationElapsed;
- (void)whiteCall:(NSString *)method arguments:(NSArray *)args generation:(NSNumber *)generation completion:(void (^)(id))completion;
- (void)whiteLeave:(NSNumber *)generation roomResult:(void (^)(NSError *))roomResult completion:(void (^)(NSError *))completion;
- (void)whiteContinueAfterFailedLeave:(NSNumber *)generation error:(NSError *)error;
- (void)whiteRecoverNavigation;
- (void)whiteNavigationWillChange;
- (void (^)(id))whiteTrackSlideSyncRecovery:(NSNumber *)generation completion:(void (^)(id))completion;
- (void)whiteNotifySlideSyncRecoveries:(NSArray *)recoveries error:(NSDictionary *)error;

@property (nonatomic, copy) NSString* customResourceUrl;
@property (nonatomic, strong) WhiteboardLocalFileResourceLoader *resourceLoader;
@property (nonatomic, assign) BOOL enableHttpsScheme;
@property (nonatomic, assign) BOOL debugViewStateLoggingEnabled;
@property (nonatomic, copy) NSString *lastDebugViewStateSignature;
@property (nonatomic, strong) NSDate *lastDebugViewStateLogTime;
@property (nonatomic, strong) dispatch_source_t debugViewStateMonitorTimer;
@property (nonatomic, copy) NSString *lastDebugVisibilitySignature;

- (void)loadInitialResource;
- (instancetype)initWithFrame:(CGRect)frame
                 configuration:(WKWebViewConfiguration *)configuration
             customResourceUrl:(nullable NSString *)customResourceUrl
            enableHttpsScheme:(BOOL)enableHttpsScheme;

@end

@implementation WhiteBoardView

static const NSTimeInterval WhiteBoardViewDebugLogMinInterval = 1.5;
static const NSUInteger WhiteBoardViewDebugLogMaxTrackedSubviews = 8;
static const NSUInteger WhiteBoardViewDebugLogMaxSuperviewLevels = 4;
static const NSTimeInterval WhiteBoardViewDebugLogMonitorInterval = 4.0;
static const NSUInteger WhiteBoardViewDebugLogMaxLength = 2048;

- (instancetype)init {
    self = [self initWithEnableHttpsScheme:NO];
    return self;
}

- (instancetype)initCustomUrl:(nullable NSString *)customUrl {
    self = [self initCustomUrl:customUrl enableHttpsScheme:NO];
    return self;
}

- (instancetype)initWithEnableHttpsScheme:(BOOL)enableHttpsScheme {
    self = [self initCustomUrl:nil enableHttpsScheme:enableHttpsScheme];
    return self;
}

- (instancetype)initCustomUrl:(nullable NSString *)customUrl enableHttpsScheme:(BOOL)enableHttpsScheme {
    WKWebViewConfiguration *configuration = [[WKWebViewConfiguration alloc] init];
    self = [self initWithFrame:CGRectZero
                 configuration:configuration
             customResourceUrl:customUrl
            enableHttpsScheme:enableHttpsScheme];
    return self;
}

- (instancetype)initWithFrame:(CGRect)frame configuration:(WKWebViewConfiguration *)configuration
{
    self = [self initWithFrame:frame
                 configuration:configuration
             customResourceUrl:nil
            enableHttpsScheme:NO];
    return self;
}

- (instancetype)initWithFrame:(CGRect)frame
                 configuration:(WKWebViewConfiguration *)configuration
             customResourceUrl:(nullable NSString *)customResourceUrl
            enableHttpsScheme:(BOOL)enableHttpsScheme
{
    configuration.allowsInlineMediaPlayback = YES;
    configuration.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
    
    self = [super initWithFrame:frame configuration:configuration];
    if (!self) {
        return nil;
    }
    _whiteState = @"idle";
    _whiteGeneration = @0;
    _whiteReady = [NSMutableArray array];
    _whiteViewId = NSUUID.UUID.UUIDString;
    _customResourceUrl = [customResourceUrl copy];
    _enableHttpsScheme = enableHttpsScheme;
    
    if (@available(iOS 11.0, *)) {
        self.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    }
    
    _commonCallbacks = [[WhiteCommonCallbacks alloc] init];
    [self addJavascriptObject:_commonCallbacks namespace:@"sdk"];
    
    self.scrollView.scrollEnabled = NO;
    
    self.recorder = [[BridgeCallRecorder alloc] initWithRecordKeys:@{
        @"sdk.newWhiteSdk": @(FALSE),
        @"sdk.updateNativeFontFaceCSS": @(FALSE),
        @"sdk.asyncInsertFontFaces": @(FALSE),
        @"sdk.updateNativeTextareaFont": @(FALSE),
        @"sdk.registerApp": @(TRUE),
        @"sdk.joinRoom": @(TRUE)
    }];
    if (self.enableHttpsScheme) {
        self.resourceLoader = [[WhiteboardLocalFileResourceLoader alloc] initWithWebView:self resourceBundle:[self whiteSDKBundle]];
    }
    [self loadInitialResource];
    
#if DEBUG
    if (@available(iOS 16.4, *)) {
        self.inspectable = YES;
    } else {
        // Fallback on earlier versions
    }
#endif
    
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardHandler:) name:UIKeyboardWillChangeFrameNotification object:nil];
    return self;
}

- (void)dealloc
{
    if (_whiteIdentity) {
        WhiteBoardView *owner = [WhiteOwners() objectForKey:_whiteIdentity];
        if (!owner || owner == self) [WhiteOwners() removeObjectForKey:_whiteIdentity];
    }
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [self white_stopDebugViewStateMonitor];
    // Releasing a WKWebView is its destruction API. A pending replacement must
    // not depend on receiving another reply from this disappearing document.
    WhiteReplacement *request = _whiteReplacement;
    if (request && WhiteReplacements()[request.identity] == request) {
        request.waiting = NO;
        [WhiteReplacements() removeObjectForKey:request.identity];
    }
    NSArray *callbacks = _whiteCloseCallbacks.copy;
    void (^pending)(NSError *) = _whitePending;
    NSArray *preparing = _whitePreparationWaiters.copy;
    NSArray *recoveries = _whiteSlideSyncRecoveries.allValues;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (request) request.failure(WhiteLifecycleError(@"HostInvalid"));
        else if (pending) pending(WhiteLifecycleError(@"HostInvalid"));
        for (void (^callback)(NSError *) in preparing) callback(WhiteLifecycleError(@"HostInvalid"));
        for (void (^callback)(NSError *) in callbacks) callback(nil);
        for (void (^callback)(id) in recoveries) callback(WhiteSlideSyncRecoveryInvalidated());
    });
}

- (NSURL *)resourceURL {
    if (self.customResourceUrl) {
        return [NSURL URLWithString:self.customResourceUrl];
    }
    return [NSURL fileURLWithPath:[[self whiteSDKBundle] pathForResource:@"index" ofType:@"html"]];
}

- (void)reloadFromCrash:(void (^)(void))completionHandler {
    [self logDebugViewStateWithReason:@"reloadFromCrash.begin" force:YES];
    // The old transport cannot be certified closed after a renderer exit. Never replay join implicitly.
    [self whiteInvalidate];
    if (completionHandler) completionHandler();
}

static NSError *WhiteLifecycleError(NSString *message) {
    return [NSError errorWithDomain:@"WhiteLifecycle" code:-1100 userInfo:@{NSLocalizedDescriptionKey: message ?: @"LifecycleError"}];
}
static BOOL WhiteLeaveRetainsRoom(NSError *error) {
    NSString *code = error.userInfo[@"code"];
    return [code isEqualToString:@"LeavePending"] || [code isEqualToString:@"LeaveRetryable"];
}
static id WhiteLifecycleFailureWithCode(NSString *message, NSString *code) {
    NSMutableDictionary *payload = [@{@"message": message ?: @"LifecycleError"} mutableCopy];
    if (code) payload[@"code"] = code;
    NSDictionary *value = @{@"__error": payload};
    return [[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:value options:0 error:nil] encoding:NSUTF8StringEncoding];
}
static id WhiteLifecycleFailure(NSString *message) {
    return WhiteLifecycleFailureWithCode(message, nil);
}
- (BOOL)whiteClaimSdk {
    [self whiteRecoverNavigation];
    @synchronized (self) {
        if (self.whiteInvalid) return NO;
        if (self.whiteSdkClaimed) return YES;
        self.whiteSdkClaimed = YES;
    }
    [self whiteHandshake:NO];
    return YES;
}
- (BOOL)whiteReplacementIsCurrent:(WhiteReplacement *)request {
    return request.waiting && self.whiteReplacement == request && WhiteReplacements()[request.identity] == request;
}
- (void)whiteCancelReplacement:(WhiteReplacement *)request {
    if (!request.waiting) return;
    request.waiting = NO;
    if (WhiteReplacements()[request.identity] == request) [WhiteReplacements() removeObjectForKey:request.identity];
    if (request.host.whiteReplacement == request) request.host.whiteReplacement = nil;
    request.failure(WhiteLifecycleError(@"Cancelled"));
}
- (void)whiteFinishReplacement:(WhiteReplacement *)request error:(NSError *)error {
    if (![self whiteReplacementIsCurrent:request]) return;
    request.waiting = NO; [WhiteReplacements() removeObjectForKey:request.identity]; self.whiteReplacement = nil;
    if (error) request.failure(error);
    else { [WhiteOwners() setObject:self forKey:request.identity]; self.whiteIdentity = request.identity; request.start(request.generation); }
}
- (BOOL)whiteCanConfigureCallbacks {
    return [self.whiteState isEqualToString:@"idle"] && !self.whiteReplacement;
}
- (void)whiteReplaceRoom:(NSString *)identity configuration:(NSDictionary *)configuration timeout:(NSTimeInterval)timeout bind:(void (^)(void))bind start:(void (^)(NSNumber *))start failure:(void (^)(NSError *))failure {
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        WhiteBoardView *self = weakSelf;
        if (!self) { failure(WhiteLifecycleError(@"HostInvalid")); return; }
        [self whiteRecoverNavigation];
        WhiteReplacement *request = [WhiteReplacement new]; request.host = self; request.identity = identity;
        request.start = start; request.failure = failure; request.waiting = YES;
        WhiteReplacement *previous = WhiteReplacements()[identity]; WhiteReplacement *local = self.whiteReplacement;
        WhiteReplacements()[identity] = request; self.whiteReplacement = request;
        if (previous) [previous.host whiteCancelReplacement:previous];
        if (local && local != previous) [self whiteCancelReplacement:local];
        if (![self whiteReplacementIsCurrent:request]) return;
        NSNumber *localGeneration = self.whiteGeneration;
        [self whiteLeave:localGeneration completion:^(NSError *error) {
            WhiteBoardView *self = weakSelf;
            if (!self) return;
            if (![self whiteReplacementIsCurrent:request]) return;
            if (WhiteLeaveRetainsRoom(error)) { [self whiteFinishReplacement:request error:error]; return; }
            if (error) [self whiteContinueAfterFailedLeave:localGeneration error:error];
            void (^closed)(NSError *) = ^(NSError *closeError) {
                WhiteBoardView *self = weakSelf;
                if (!self) return;
                if (![self whiteReplacementIsCurrent:request]) return;
                if (WhiteLeaveRetainsRoom(closeError)) { [self whiteFinishReplacement:request error:closeError]; return; }
                request.generation = [self whiteBeginCreation:@(timeout) cancellation:^(NSError *error) { [weakSelf whiteFinishReplacement:request error:error]; }];
                if (!request.generation) { [self whiteFinishReplacement:request error:WhiteLifecycleError(@"Busy")]; return; }
                [WhiteOwners() setObject:self forKey:identity]; self.whiteIdentity = identity;
                bind();
                [self whitePrepareConfiguration:configuration timeout:timeout admitted:YES completion:^(NSError *setupError) {
                    WhiteBoardView *self = weakSelf;
                    if (!self) return;
                    if (![self whiteReplacementIsCurrent:request] || ![self whiteCurrent:request.generation]) return;
                    if (setupError) [self whiteComplete:request.generation success:NO];
                    [self whiteFinishReplacement:request error:setupError];
                }];
            };
            // The target owner may have switched identity while this host was closing.
            WhiteBoardView *old = [WhiteOwners() objectForKey:identity];
            if (old && old != self) {
                __weak WhiteBoardView *weakOld = old;
                NSNumber *oldGeneration = old.whiteGeneration;
                [old whiteLeave:oldGeneration completion:^(NSError *error) {
                    if (![weakSelf whiteReplacementIsCurrent:request]) return;
                    if (error && !WhiteLeaveRetainsRoom(error)) [weakOld whiteContinueAfterFailedLeave:oldGeneration error:error];
                    closed(error);
                }];
            } else closed(nil);
        }];
    });
}
- (void)whiteHandshake:(BOOL)restoreSdk {
    __weak typeof(self) weakSelf = self;
    NSUInteger epoch = self.whiteDocumentEpoch;
    if (self.whiteRecoveryToken) {
        // A late dsinit from the page being replaced can flush the bridge queue.
        // Wait for the document requested by recovery before accepting its handshake.
        NSString *probe = [NSString stringWithFormat:@"window.location.search.indexOf('__whiteNativeRecovery=%@') >= 0 && !!(window.bridge && window.bridge.getFunction && window.bridge.getFunction('sdk.getLifecycle'))", self.whiteRecoveryToken];
        [self evaluateJavaScript:probe completionHandler:^(id value, NSError *error) {
            WhiteBoardView *self = weakSelf;
            if (!self || self.whiteInvalid || epoch != self.whiteDocumentEpoch || self.whiteDocument) return;
            if (!error && [value respondsToSelector:@selector(boolValue)] && [value boolValue]) {
                self.whiteRecoveryToken = nil;
                [self whiteHandshake:restoreSdk];
            } else if (NSDate.date.timeIntervalSince1970 >= self.whiteRecoveryDeadline) {
                [self whiteInvalidate];
            } else {
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                    WhiteBoardView *self = weakSelf;
                    if (self && !self.whiteInvalid && epoch == self.whiteDocumentEpoch) [self whiteHandshake:restoreSdk];
                });
            }
        }];
        return;
    }
    [self callHandler:@"sdk.getLifecycle" arguments:nil completionHandler:^(id envelope) {
        WhiteBoardView *self = weakSelf;
        if (!self) return;
        @synchronized (self) {
            if (self.whiteInvalid || epoch != self.whiteDocumentEpoch || self.whiteDocument) return;
            NSString *json = [envelope isKindOfClass:NSDictionary.class] ? envelope[@"value"] : nil;
            NSDictionary *value = json ? [NSJSONSerialization JSONObjectWithData:[json dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil] : nil;
            if (![value[@"documentId"] isKindOfClass:NSString.class]) { [self whiteInvalidate]; return; }
            if ([value[@"documentId"] isEqual:self.whiteRetiredDocument]) return;
            self.whiteDocument = value[@"documentId"];
            id capability = value[@"supportsIllusionQueueLength"];
            self.whiteSupportsIllusionQueueLength = [capability isKindOfClass:NSNumber.class] &&
                CFGetTypeID((__bridge CFTypeRef)capability) == CFBooleanGetTypeID() && [capability boolValue];
            NSArray *work = self.whiteReady.copy; [self.whiteReady removeAllObjects];
            if (restoreSdk && self.whiteSdkInitArgs) [self whiteConfigureConfiguration:self.whiteSdkInitArgs.firstObject completion:nil];
            for (void (^block)(void) in work) block();
        }
    }];
}
- (NSNumber *)whiteBeginWithCancellation:(void (^)(NSError *))cancel {
    if (self.whiteReplacement) return nil;
    // Player creation is cancelled explicitly by the host, without a fixed deadline.
    return [self whiteBeginCreation:nil cancellation:cancel];
}
- (NSNumber *)whiteBeginCreation:(NSNumber * _Nullable)timeout cancellation:(void (^)(NSError *))cancel {
    @synchronized (self) {
        if (self.whiteInvalid || ![self.whiteState isEqualToString:@"idle"]) return nil;
        self.whiteState = @"joining";
        self.whiteGeneration = @(self.whiteGeneration.unsignedLongLongValue + 1);
        self.whitePending = cancel; self.whiteCloseCallbacks = nil; self.whiteCloseCompleted = NO; self.whiteCloseError = nil;
        NSNumber *generation = self.whiteGeneration;
        __weak typeof(self) weakSelf = self;
        if (timeout) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(timeout.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            WhiteBoardView *self = weakSelf;
            if (!self) return;
            @synchronized (self) {
                if (![self.whiteGeneration isEqual:generation] || !self.whitePending || ![self.whiteState isEqualToString:@"joining"]) return;
                self.whiteState = @"closing";
                void (^pending)(NSError *) = self.whitePending; self.whitePending = nil;
                pending(WhiteLifecycleError(@"JoinTimeout"));
                [self whiteLeave:generation completion:nil];
            }
        });
        return generation;
    }
}
- (BOOL)whiteContinueJoin:(NSNumber *)generation cancellation:(void (^)(NSError *))cancel {
    if (![self whiteCurrent:generation] || !self.whitePending) return NO;
    self.whitePending = cancel;
    return YES;
}
- (BOOL)whiteComplete:(NSNumber *)generation success:(BOOL)success {
    @synchronized (self) {
        if (self.whiteInvalid || ![generation isEqual:self.whiteGeneration] || !self.whitePending) return NO;
        self.whitePending = nil;
        if (success) self.whiteState = @"active";
        else if (![self.whiteState isEqualToString:@"idle"] && ![self.whiteState isEqualToString:@"closing"]) self.whiteState = @"blocked";
        return YES;
    }
}
- (BOOL)whiteCurrent:(NSNumber *)generation {
    return !self.whiteInvalid && [generation isEqual:self.whiteGeneration] &&
        ([self.whiteState isEqualToString:@"joining"] || [self.whiteState isEqualToString:@"active"]);
}
- (WhiteBoardView *)whiteScopedBridge:(NSNumber *)generation {
    WhiteScopedBridge *bridge = [WhiteScopedBridge alloc]; bridge.target = self; bridge.generation = generation;
    return (WhiteBoardView *)bridge;
}
- (NSDictionary *)whiteScope:(NSNumber *)generation {
    return @{@"documentId": self.whiteDocument ?: @"", @"generation": generation ?: self.whiteGeneration};
}
- (void (^)(id))whiteTrackSlideSyncRecovery:(NSNumber *)generation completion:(void (^)(id))completion {
    @synchronized (self) {
        if (![self whiteCurrent:generation]) {
            completion(WhiteSlideSyncRecoveryInvalidated());
            return nil;
        }
        if (!self.whiteSlideSyncRecoveries) self.whiteSlideSyncRecoveries = [NSMutableDictionary dictionary];
        NSString *identifier = NSUUID.UUID.UUIDString;
        self.whiteSlideSyncRecoveries[identifier] = [completion copy];
        __weak typeof(self) weakSelf = self;
        return [^(id value) {
            WhiteBoardView *self = weakSelf;
            void (^callback)(id);
            @synchronized (self) {
                callback = self.whiteSlideSyncRecoveries[identifier];
                [self.whiteSlideSyncRecoveries removeObjectForKey:identifier];
            }
            if (callback) callback(value);
        } copy];
    }
}
- (void)whiteCall:(NSString *)method arguments:(NSArray *)args generation:(NSNumber *)generation completion:(void (^)(id))completion {
    dispatch_main_async_safe(^{
        if (self.whiteInvalid) { if (completion) completion(WhiteLifecycleFailure(@"HostInvalid")); return; }
        if (!self.whiteDocument) {
            __weak typeof(self) weakSelf = self;
            [self.whiteReady addObject:^{ [weakSelf whiteCall:method arguments:args generation:generation completion:completion]; }];
            return;
        }
        if ([method isEqualToString:@"sdk.newWhiteSdk"] && generation.unsignedLongLongValue > 0 &&
            ![self whiteCurrent:generation]) return;
        if ([method isEqualToString:@"sdk.newWhiteSdk"]) self.whiteSdkInitArgs = args;
        BOOL queueLengthQuery = [method isEqualToString:@"room.getIllusionQueueLength"];
        if (queueLengthQuery && ![self whiteCurrent:generation]) {
            if (completion) completion(WhiteLifecycleFailure(@"StaleScope"));
            return;
        }
        if (queueLengthQuery && !self.whiteSupportsIllusionQueueLength) {
            if (completion) completion(WhiteLifecycleFailure(@"UnsupportedBridgeMethod"));
            return;
        }
        NSMutableArray *values = [NSMutableArray arrayWithObject:@{@"__whiteScope": [self whiteScope:generation]}];
        [values addObjectsFromArray:args ?: @[]];
        __weak typeof(self) weakSelf = self;
        void (^response)(id) = completion ? ^(id envelope) {
            WhiteBoardView *self = weakSelf;
            if (!self) return;
            if (![envelope isKindOfClass:NSDictionary.class] || ![envelope[@"scope"] isEqual:[self whiteScope:generation]] || self.whiteInvalid ||
                (queueLengthQuery && ![self whiteCurrent:generation])) {
                if (completion) completion(WhiteLifecycleFailure(@"StaleScope")); return;
            }
            completion(envelope[@"value"] == NSNull.null ? nil : envelope[@"value"]);
        } : nil;
        @try { [self callHandler:method arguments:values completionHandler:response]; }
        @catch (NSException *exception) { if (completion) completion(WhiteLifecycleFailure(exception.reason ?: @"BridgeCallFailed")); }
    });
}
- (void)whiteNotifySlideSyncRecoveries:(NSArray *)recoveries error:(NSDictionary *)error {
    if (recoveries.count) dispatch_async(dispatch_get_main_queue(), ^{
        for (void (^callback)(id) in recoveries) callback(error);
    });
}
- (void)whiteFinishLeave:(NSNumber *)generation attempt:(NSUInteger)attempt value:(id)value {
    @synchronized (self) {
        if (![generation isEqual:self.whiteGeneration] || attempt != self.whiteCloseAttempt || !self.whiteCloseCallbacks) return;
        NSDictionary *dict = [value isKindOfClass:NSString.class] ? [NSJSONSerialization JSONObjectWithData:[value dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil] : nil;
        BOOL retryable = [dict[@"__error"][@"code"] isEqual:@"LeaveRetryable"];
        self.whiteCloseError = dict[@"__error"] ? WhiteLifecycleError(dict[@"__error"][@"message"]) : nil;
        if (!dict) self.whiteCloseError = WhiteLifecycleError(@"InvalidCloseResult");
        if (retryable) {
            self.whiteCloseError = [NSError errorWithDomain:self.whiteCloseError.domain code:self.whiteCloseError.code
                                                  userInfo:@{NSLocalizedDescriptionKey: self.whiteCloseError.localizedDescription, @"code": @"LeaveRetryable"}];
        }
        self.whiteCloseCompleted = !retryable;
        self.whiteState = retryable ? @"active" : (self.whiteCloseError ? @"blocked" : @"idle");
        if (!self.whiteCloseError && self.whiteIdentity && [WhiteOwners() objectForKey:self.whiteIdentity] == self) [WhiteOwners() removeObjectForKey:self.whiteIdentity];
        NSArray *callbacks = self.whiteCloseCallbacks.copy; self.whiteCloseCallbacks = nil;
        NSError *closeError = self.whiteCloseError;
        [self whiteFinishRoomDisconnect:closeError];
        for (void (^callback)(NSError *) in callbacks) callback(closeError);
    }
}
- (void)whiteLeaveRoom:(void (^)(NSError *))completion {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.whiteReplacement) [self whiteCancelReplacement:self.whiteReplacement];
        [self whiteLeave:nil completion:completion];
    });
}
- (void)whiteReportPendingLeaveTimeout:(NSNumber *)generation attempt:(NSUInteger)attempt {
    @synchronized (self) {
        if (![generation isEqual:self.whiteGeneration] || attempt != self.whiteCloseAttempt || !self.whiteCloseCallbacks) return;
        NSError *timeout = [NSError errorWithDomain:@"WhiteLifecycle" code:-1100
                                           userInfo:@{NSLocalizedDescriptionKey: @"LeaveTimeout", @"code": @"LeavePending"}];
        self.whiteCloseError = timeout;
        NSArray *callbacks = self.whiteCloseCallbacks.copy;
        [self.whiteCloseCallbacks removeAllObjects];
        for (void (^callback)(NSError *) in callbacks) callback(timeout);
    }
}
- (void)whiteLeave:(NSNumber *)generation completion:(void (^)(NSError *))completion {
    [self whiteLeave:generation roomResult:nil completion:completion];
}
- (void)whiteDisconnectRoom:(void (^)(NSError *))settled completion:(void (^)(void))completion {
    [self whiteLeave:nil roomResult:settled completion:^(NSError *error) {
        if (completion) completion();
    }];
}
- (void)whiteFinishRoomDisconnect:(NSError *)error {
    void (^settled)(NSError *) = self.whiteRoomCloseResult;
    self.whiteRoomCloseResult = nil;
    if (settled) settled(error);
}
- (void)whiteLeave:(NSNumber *)generation roomResult:(void (^)(NSError *))roomResult completion:(void (^)(NSError *))completion {
    @synchronized (self) {
        generation = generation ?: self.whiteGeneration;
        BOOL stale = self.whiteInvalid || ![generation isEqual:self.whiteGeneration];
        if (self.whiteDestroyed || stale || self.whiteCloseCompleted ||
            [self.whiteState isEqualToString:@"idle"]) {
            NSError *error = self.whiteDestroyed ? nil : (stale ? WhiteLifecycleError(@"StaleScope") : self.whiteCloseError);
            if (roomResult) roomResult(error);
            if (completion) completion(error);
            return;
        }
        // The public deadline drains only the public waiters. Keep the
        // initiating Room's observer with the authoritative close attempt.
        if (roomResult) self.whiteRoomCloseResult = roomResult;
        if (self.whiteCloseCallbacks) {
            if (completion && self.whiteCloseError) completion(self.whiteCloseError);
            else if (completion) [self.whiteCloseCallbacks addObject:completion];
            return;
        }
        BOOL wasActive = [self.whiteState isEqualToString:@"active"];
        self.whiteCloseError = nil;
        self.whiteState = @"closing"; self.whiteCloseCallbacks = [NSMutableArray array];
        NSUInteger attempt = ++self.whiteCloseAttempt;
        // This WebView may be reused; retire its Room's recoveries before the next generation.
        NSArray *recoveries = self.whiteSlideSyncRecoveries.allValues;
        [self.whiteSlideSyncRecoveries removeAllObjects];
        [self whiteNotifySlideSyncRecoveries:recoveries error:@{@"__error": @{
            @"code": @"SLIDE_SYNC_RECOVERY_CANCELLED", @"message": @"Room is closing"
        }}];
        if (completion) [self.whiteCloseCallbacks addObject:completion];
        void (^pending)(NSError *) = self.whitePending; self.whitePending = nil;
        if (pending) pending(WhiteLifecycleError(@"Cancelled"));
        if (pending) [self whiteCancelPreparation];
        __weak typeof(self) weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            if (wasActive) [weakSelf whiteReportPendingLeaveTimeout:generation attempt:attempt];
            else [weakSelf whiteFinishLeave:generation attempt:attempt value:WhiteLifecycleFailure(@"LeaveTimeout")];
        });
        @try {
            [self whiteCall:@"sdk.leaveRoom" arguments:nil generation:generation completion:^(id value) {
                [weakSelf whiteFinishLeave:generation attempt:attempt value:value];
            }];
        } @catch (NSException *exception) {
            [self whiteFinishLeave:generation attempt:attempt value:WhiteLifecycleFailure(exception.reason ?: @"LeaveFailed")];
        }
    }
}
- (void)whiteContinueAfterFailedLeave:(NSNumber *)generation error:(NSError *)error {
    if (![generation isEqual:self.whiteGeneration]) return;
    NSString *message = error.localizedDescription ?: @"LeaveFailed";
    @try { [self.commonCallbacks logger:@{@"funName":@"leaveRoomFailed", @"message":message, @"replacementPolicy":@"continue"}]; }
    @catch (NSException *exception) { NSLog(@"WhiteSDK leave logger failed: %@", exception.reason); }
    // Enqueue the old scope before advancing Native generation; whiteCall defers its scope check.
    @try { [self callHandler:@"sdk.continueAfterLeaveFailure" arguments:@[@{@"__whiteScope":[self whiteScope:generation]}, message] completionHandler:nil]; }
    @catch (NSException *exception) { NSLog(@"WhiteSDK failed to notify old room logger: %@", exception.reason); }
    if (self.whiteIdentity && [WhiteOwners() objectForKey:self.whiteIdentity] == self) [WhiteOwners() removeObjectForKey:self.whiteIdentity];
    self.whiteIdentity = nil;
    self.whiteGeneration = @(self.whiteGeneration.unsignedLongLongValue + 1);
    self.whiteCloseCompleted = NO; self.whiteCloseError = nil;
    self.whiteState = self.whiteInvalid ? @"blocked" : @"idle";
}
- (void)whiteInvalidate {
    @synchronized (self) {
        if (self.whiteInvalid) return;
        self.whiteInvalid = YES; self.whiteState = @"blocked"; [self.whiteReady removeAllObjects];
        NSArray *recoveries = self.whiteSlideSyncRecoveries.allValues;
        [self.whiteSlideSyncRecoveries removeAllObjects];
        self.whiteDocumentEpoch++;
        [self whiteFinishPreparation:WhiteLifecycleError(@"HostInvalid")];
        self.whitePrepared = NO;
        if (self.whiteReplacement) [self whiteFinishReplacement:self.whiteReplacement error:WhiteLifecycleError(@"HostInvalid")];
        void (^pending)(NSError *) = self.whitePending; self.whitePending = nil;
        if (pending) pending(WhiteLifecycleError(@"HostInvalid"));
        NSArray *callbacks = self.whiteCloseCallbacks.copy; self.whiteCloseCallbacks = nil;
        [self whiteFinishRoomDisconnect:WhiteLifecycleError(@"HostInvalid")];
        for (void (^callback)(NSError *) in callbacks) callback(WhiteLifecycleError(@"HostInvalid"));
        // Business completion may immediately prepare this WebView again.
        // Run it after the invalidation and its enclosing teardown have returned.
        [self whiteNotifySlideSyncRecoveries:recoveries error:WhiteSlideSyncRecoveryInvalidated()];
    }
}
// Renderer termination is a completed local teardown, not a failed JS leave.
- (void)whiteDestroy {
    @synchronized (self) {
        if (self.whiteDestroyed) return;
        self.whiteDestroyed = YES;
        if (self.whiteIdentity && [WhiteOwners() objectForKey:self.whiteIdentity] == self) [WhiteOwners() removeObjectForKey:self.whiteIdentity];
        NSArray *callbacks = self.whiteCloseCallbacks.copy; self.whiteCloseCallbacks = nil;
        [self whiteInvalidate];
        self.whiteCloseCompleted = YES; self.whiteCloseError = nil;
        for (void (^callback)(NSError *) in callbacks) callback(nil);
    }
}
// Keep original sync/async event signatures and URL conversion; only validate and remove the envelope.
- (NSString *)call:(NSString *)method :(NSString *)arguments {
    if ([method hasPrefix:@"_dsb."]) return [super call:method :arguments];
    NSMutableDictionary *args = [[NSJSONSerialization JSONObjectWithData:[arguments dataUsingEncoding:NSUTF8StringEncoding] options:NSJSONReadingMutableContainers error:nil] mutableCopy];
    id payload = args[@"data"];
    NSDictionary *envelope = [payload isKindOfClass:NSDictionary.class] ? payload : nil;
    NSDictionary *scope = [envelope[@"scope"] isKindOfClass:NSDictionary.class] ? envelope[@"scope"] : nil;
    // RTC and PCM retain their legacy flat payloads (including 0, null and sample arrays).
    // They belong to the current WebView's active Room, rather than the scoped SDK event wire.
    BOOL legacyAudio = ([method hasPrefix:@"rtc."] || [method hasPrefix:@"pcm."]) && !scope;
    if (legacyAudio) {
        if (self.whiteInvalid || !self.whiteDocument ||
            !([self.whiteState isEqualToString:@"joining"] || [self.whiteState isEqualToString:@"active"])) return @"{\"code\":0}";
        return [super call:method :arguments];
    }
    if (self.whiteInvalid || ![scope[@"documentId"] isEqual:self.whiteDocument] ||
        ([scope[@"generation"] unsignedLongLongValue] && ![scope[@"generation"] isEqual:self.whiteGeneration])) return @"{\"code\":0}";
    if ([method isEqualToString:@"sdk.documentNavigating"]) {
        [self whiteNavigationWillChange]; return @"{\"code\":0}";
    }
    BOOL isScopedRoomEvent = [method isEqualToString:@"room.fireIllusionQueuePressure"] ||
        [method isEqualToString:@"room.fireActionQueueError"] || [method isEqualToString:@"room.fireActionFrameResult"] ||
        [method isEqualToString:@"room.fireNoteDrainError"] || [method isEqualToString:@"room.fireViewStorageDeleteError"];
    if (isScopedRoomEvent && (![scope[@"generation"] unsignedLongLongValue] ||
                            [self.whiteState isEqualToString:@"idle"])) return @"{\"code\":0}";
    BOOL isJoiningOrActiveEvent = [method isEqualToString:@"sdk.roomInitializationProgress"] ||
        [method isEqualToString:@"sdk.slideRenderStart"] || [method isEqualToString:@"sdk.slideRenderEnd"];
    if (isJoiningOrActiveEvent &&
        (![scope[@"generation"] unsignedLongLongValue] ||
         !([self.whiteState isEqualToString:@"joining"] || [self.whiteState isEqualToString:@"active"]))) return @"{\"code\":0}";
    if ([method isEqualToString:@"sdk.lifecycleState"]) {
        NSString *next = envelope[@"value"][@"state"];
        if ([next isEqualToString:@"blocked"] || ([next isEqualToString:@"idle"] && self.whiteCloseCompleted && !self.whiteCloseError)) self.whiteState = next;
        return @"{\"code\":0}";
    }
    args[@"data"] = envelope[@"value"] ?: NSNull.null;
    NSString *unwrapped = [[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:args options:0 error:nil] encoding:NSUTF8StringEncoding];
    return [super call:method :unwrapped];
}
- (WKNavigation *)loadRequest:(NSURLRequest *)request {
    [self whiteNavigationWillChange];
    return [super loadRequest:request];
}
- (WKNavigation *)loadHTMLString:(NSString *)string baseURL:(NSURL *)baseURL {
    [self whiteNavigationWillChange];
    return [super loadHTMLString:string baseURL:baseURL];
}
- (WKNavigation *)loadData:(NSData *)data MIMEType:(NSString *)type characterEncodingName:(NSString *)encoding baseURL:(NSURL *)baseURL {
    [self whiteNavigationWillChange];
    return [super loadData:data MIMEType:type characterEncodingName:encoding baseURL:baseURL];
}
- (void)whiteNavigationWillChange {
    if (!self.whiteDocument || self.whiteInvalid || self.whiteDestroyed) return;
    self.whiteNavigationInvalid = YES;
    if (![self.whiteState isEqualToString:@"idle"]) {
        __weak typeof(self) weakSelf = self;
        [self whiteLeave:self.whiteGeneration completion:^(NSError *error) {
            @try { if (error) [weakSelf.commonCallbacks logger:@{@"funName":@"roomNavigation", @"message":error.localizedDescription, @"replacementPolicy":@"continue"}]; }
            @catch (NSException *exception) { NSLog(@"WhiteSDK navigation logger failed: %@", exception.reason); }
        }];
        @try { [self.commonCallbacks logger:@{@"funName":@"roomNavigation", @"message":@"Room document navigated; closure unconfirmed, next join will restore the SDK page", @"replacementPolicy":@"continue"}]; }
        @catch (NSException *exception) { NSLog(@"WhiteSDK navigation logger failed: %@", exception.reason); }
    }
    [self whiteInvalidate];
}
- (void)whiteRecoverNavigation {
    if (!self.whiteNavigationInvalid || self.whiteDestroyed) return;
    self.whiteNavigationInvalid = NO; self.whiteInvalid = NO;
    if (self.whiteIdentity && [WhiteOwners() objectForKey:self.whiteIdentity] == self) [WhiteOwners() removeObjectForKey:self.whiteIdentity];
    self.whiteIdentity = nil;
    self.whiteRetiredDocument = self.whiteDocument; self.whiteDocument = nil; self.whiteSupportsIllusionQueueLength = NO; self.whiteDocumentEpoch++;
    self.whiteGeneration = @(self.whiteGeneration.unsignedLongLongValue + 1); self.whiteState = @"idle";
    self.whitePending = nil; self.whiteCloseCallbacks = nil; self.whiteCloseCompleted = NO; self.whiteCloseError = nil;
    [self.whiteReady removeAllObjects]; [self whiteCancelPreparation];
    [self resetCallInfoList];
    self.whiteRecoveryToken = NSUUID.UUID.UUIDString;
    self.whiteRecoveryDeadline = NSDate.date.timeIntervalSince1970 + 30;
    [self loadInitialResource];
    [self whiteHandshake:YES];
}
- (WKNavigation *)reload {
    if (!self.whiteDocument || self.whiteInvalid) return [super reload];
    BOOL closed = [self.whiteState isEqualToString:@"idle"] &&
        (self.whiteGeneration.unsignedLongLongValue == 0 || (self.whiteCloseCompleted && !self.whiteCloseError));
    if (!closed) { [self whiteNavigationWillChange]; return [super reload]; }
    [self whiteCancelPreparation];
    self.whiteRetiredDocument = self.whiteDocument; self.whiteDocument = nil; self.whiteSupportsIllusionQueueLength = NO; self.whiteDocumentEpoch++;
    self.whiteGeneration = @(self.whiteGeneration.unsignedLongLongValue + 1);
    [self.whiteReady removeAllObjects]; self.whiteCloseCallbacks = nil; self.whiteCloseCompleted = NO; self.whiteCloseError = nil;
    [self resetCallInfoList];
    WKNavigation *navigation = [super reload];
    [self whiteHandshake:YES];
    return navigation;
}

#pragma mark - Keyboard Notification
- (void)keyboardHandler:(NSNotification *)notification
{
    if (self.disableKeyboardHandler) {
        return;
    }
    
    CGPoint offset = self.scrollView.contentOffset;
    if (offset.y != 0) {
        NSDictionary *userInfo = notification.userInfo;
        NSTimeInterval interval = [userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
        CGRect beginFrame = [userInfo[UIKeyboardFrameBeginUserInfoKey] CGRectValue];
        CGRect endFrame = [userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
        //适配第三方输入法主动修改自身大小的行为
        if (CGRectGetMaxY(beginFrame) == CGRectGetMinY(endFrame)) {
            [UIView animateWithDuration:interval animations:^{
                self.scrollView.contentOffset = CGPointMake(offset.x, 0);
            }];
        }
    }
}

- (void)setBounds:(CGRect)bounds
{
    [super setBounds:bounds];
    [self autoRefresh];
}

- (void)setHidden:(BOOL)hidden
{
    [super setHidden:hidden];
    [self logDebugViewStateWithReason:hidden ? @"setHidden:YES" : @"setHidden:NO" force:YES];
}

- (void)layoutSubviews {
    // workaround：WKWebView 空项目，不需要这么操作，只需要 opaque 设置后即可，不知道为何在当前项目，会有一个白色的 OverlayView 一瞬间出现在最前面。
    if (self.backgroundColor && self.subviews.count > 0) {
        self.subviews.lastObject.backgroundColor = self.backgroundColor;
    }
    [super layoutSubviews];
    [self logDebugViewStateWithReason:@"layoutSubviews" force:NO];
}

- (void)didMoveToSuperview {
    [super didMoveToSuperview];
    [self logDebugViewStateWithReason:@"didMoveToSuperview" force:YES];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self logDebugViewStateWithReason:@"didMoveToWindow" force:YES];
}

- (void)autoRefresh
{
    if (self.room || self.player) {
        [self callHandler:@"displayer.refreshViewSize" arguments:nil];
    }
}

#pragma mark - Private.h Methods
- (NSUInteger)whitePreparationRevision { return self.whitePreparationEpoch; }
- (NSDictionary *)whitePreparationInfo:(NSDictionary *)configuration {
    return @{@"ready":@(!self.whiteInvalid && self.whitePrepared && [configuration isEqual:self.whitePreparationConfiguration]),
             @"viewId":self.whiteViewId ?: @"", @"documentId":self.whiteDocument ?: @"",
             @"setupCount":@(self.whiteSetupCount), @"elapsedMs":@(self.whitePreparationElapsed * 1000),
             @"generation":self.whiteGeneration ?: @0, @"roomState":self.whiteState ?: @"idle"};
}
- (void)whiteLogPreload:(NSString *)event {
    NSMutableDictionary *info = [[self whitePreparationInfo:self.whitePreparationConfiguration] mutableCopy];
    info[@"event"] = event; info[@"uptimeMs"] = @(NSProcessInfo.processInfo.systemUptime * 1000);
    [self.commonCallbacks logger:@{@"WhitePreload":info}];
}
- (void)whiteFinishPreparation:(NSError *)error {
    NSArray *waiters = self.whitePreparationWaiters.copy;
    self.whitePreparationWaiters = nil;
    self.whitePreparationEpoch++;
    if (!waiters) return;
    self.whitePrepared = !error;
    self.whitePreparationElapsed = NSProcessInfo.processInfo.systemUptime - self.whitePreparationStarted;
    [self whiteLogPreload:error ? @"prepare_failed" : @"prepare_ready"];
    for (void (^callback)(NSError *) in waiters) callback(error);
}
- (void)whiteCancelPreparation {
    dispatch_main_async_safe(^{
        self.whitePrepared = NO;
        [self whiteFinishPreparation:WhiteLifecycleError(@"Cancelled")];
    });
}
// Background construction has no deadline. Explicit preparation and join retain their own deadlines.
- (void)whiteConfigureConfiguration:(NSDictionary *)configuration completion:(void (^)(NSError *))completion {
    [self whitePrepareConfiguration:configuration timeout:0 admitted:NO completion:completion];
}
- (void)whitePrepareConfiguration:(NSDictionary *)configuration timeout:(NSTimeInterval)timeout completion:(void (^)(NSError *))completion {
    if (!isfinite(timeout) || timeout <= 0) {
        if (completion) completion(WhiteLifecycleError(@"InvalidPreparationOptions"));
        return;
    }
    [self whitePrepareConfiguration:configuration timeout:timeout admitted:NO completion:completion];
}
- (void)whitePrepareConfiguration:(NSDictionary *)configuration timeout:(NSTimeInterval)timeout admitted:(BOOL)admitted completion:(void (^)(NSError *))completion {
    dispatch_main_async_safe(^{
        [self whiteRecoverNavigation];
        if (self.whiteInvalid || !configuration || !isfinite(timeout) || timeout < 0) {
            if (completion) completion(WhiteLifecycleError(self.whiteInvalid ? @"HostInvalid" : @"InvalidPreparationOptions"));
            return;
        }
        BOOL same = [configuration isEqual:self.whitePreparationConfiguration];
        if (same && self.whitePrepared) {
            [self whiteLogPreload:@"prepare_cache_hit"];
            if (completion) completion(nil);
            return;
        }
        if ((!same && [self.whiteState isEqualToString:@"joining"] && !admitted) || (!same && ([self.whiteState isEqualToString:@"active"] || [self.whiteState isEqualToString:@"closing"] || [self.whiteState isEqualToString:@"blocked"]))) {
            if (completion) completion(WhiteLifecycleError(@"Busy"));
            return;
        }
        // Install the target attempt before invoking cancellations: a caller
        // may synchronously retry a different configuration from its callback.
        NSArray *cancelledWaiters = !same ? self.whitePreparationWaiters.copy : nil;
        if (!same) self.whitePreparationWaiters = nil;
        BOOL starting = !self.whitePreparationWaiters;
        if (starting) {
            self.whitePrepared = NO;
            self.whitePreparationConfiguration = configuration;
            self.whitePreparationWaiters = [NSMutableArray array];
            self.whitePreparationStarted = NSProcessInfo.processInfo.systemUptime;
            self.whitePreparationEpoch++;
        }
        if (completion) [self.whitePreparationWaiters addObject:completion];
        NSUInteger epoch = self.whitePreparationEpoch;
        for (void (^callback)(NSError *) in cancelledWaiters) callback(WhiteLifecycleError(@"Cancelled"));
        if (epoch != self.whitePreparationEpoch || !self.whitePreparationWaiters) return;
        // The earliest requested deadline wins for all callers sharing this attempt.
        __weak typeof(self) deadlineHost = self;
        if (timeout > 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(timeout * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            WhiteBoardView *host = deadlineHost;
            if (host.whitePreparationWaiters && epoch == host.whitePreparationEpoch) [host whiteFinishPreparation:WhiteLifecycleError(@"PrepareTimeout")];
        });
        if (!starting) return;
        [self whiteLogPreload:@"prepare_start"];
        __weak typeof(self) weakSelf = self;
        void (^start)(void) = ^{
            WhiteBoardView *host = weakSelf;
            if (!host || host.whiteInvalid || epoch != host.whitePreparationEpoch || !host.whitePreparationWaiters) return;
            host.whiteSetupCount++;
            [host whiteCall:@"sdk.newWhiteSdk" arguments:@[configuration] generation:@0 completion:^(id value) {
                WhiteBoardView *host = weakSelf;
                if (!host) return;
                if (epoch != host.whitePreparationEpoch || !host.whitePreparationWaiters) return;
                NSDictionary *result = [value isKindOfClass:NSString.class] ? [NSJSONSerialization JSONObjectWithData:[value dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil] : nil;
                NSError *error = ![result isKindOfClass:NSDictionary.class] ? WhiteLifecycleError(@"InvalidSetupResult") : result[@"__error"] ? WhiteLifecycleError(result[@"__error"][@"message"]) : nil;
                [host whiteFinishPreparation:error];
            }];
        };
        if (self.whiteDocument) start(); else [self.whiteReady addObject:[start copy]];
    });
}
- (void)setupWebSDKWithConfig:(WhiteSdkConfiguration *)config completion:(void (^) (id _Nullable value))completionHandler
{
    self.whiteSdkInitArgs = @[config];
    if ([self.whiteState isEqualToString:@"idle"]) [self callHandler:@"sdk.newWhiteSdk" arguments:@[config] completionHandler:completionHandler];
}

- (void)observeWKWebViewConsole {
    NSString *logCaptureJsScript = @"\
let oLog = console.log;\
let oWarn = console.warn;\
let oError = console.error;\
let oDebug = console.debug;\
function oneLevelObjectPrint(key, value) {\
  if (key.length === 0) { return value; }\
  if (typeof value === 'object') { return `[Object], ${key}`; }\
  return value;\
}\
function log(type, args) {\
      window.webkit.messageHandlers._netless_web_console_log_.postMessage(\
      `${type}: ${Object.values(args)\
      .map(v=> {\
          if (typeof(v) === 'undefined') {\
              return 'undefined';\
          };\
          if (typeof(v) === 'object') {\
              if (v instanceof Error) {\
                  return JSON.stringify(v, Object.getOwnPropertyNames(v));\
              }\
              return JSON.stringify(v, oneLevelObjectPrint);\
          }\
          return v.toString();\
      })\
      .map(v => v.substring(0, 3000))\
      .join(', ')}`\
  )\
}\
console.log = function() {\
    log('LOG', arguments);oLog.apply(null, arguments);\
};\
console.warn = function() {\
    log('WARN', arguments);oWarn.apply(null, arguments);\
};\
console.error = function() {\
    log('ERROR', arguments);oError.apply(null, arguments);\
};\
console.debug = function() {\
    log('DEBUG', arguments);oDebug.apply(null, arguments);\
};\
window.addEventListener('error', function(e) {\
    log('UNCAUGHT', [`${e.message} at ${e.filename}:${e.lineno}:${e.colno}`]);\
    window.e = e;\
});\
    ";
    WKUserScript *script = [[WKUserScript alloc] initWithSource:logCaptureJsScript injectionTime:WKUserScriptInjectionTimeAtDocumentEnd forMainFrameOnly:NO];
    [self.configuration.userContentController addUserScript:script];
    WebConsoleInteruptScriptHandler *handler = [[WebConsoleInteruptScriptHandler alloc] init];
    __weak typeof(self) weakSelf = self;
    handler.handler = ^(WKScriptMessage *message) {
        [weakSelf.commonCallbacks logger:@{
            @"[WhiteWKConsole]": message.body
        }];
    };
    [self.configuration.userContentController addScriptMessageHandler:handler name:@"_netless_web_console_log_"];
}

- (void)setDebugViewStateLoggingEnabled:(BOOL)enabled {
    _debugViewStateLoggingEnabled = enabled;
    [self white_updateDebugViewStateMonitor];
    if (enabled) {
        self.lastDebugViewStateSignature = nil;
        self.lastDebugViewStateLogTime = nil;
        self.lastDebugVisibilitySignature = nil;
        [self logDebugViewStateWithReason:@"debugLoggingEnabled" force:YES];
    }
}

- (void)logDebugViewStateWithReason:(NSString *)reason force:(BOOL)force {
    if (!self.debugViewStateLoggingEnabled) {
        return;
    }

    UIView *superview = self.superview;
    NSString *frameString = NSStringFromCGRect(self.frame);
    NSString *boundsString = NSStringFromCGRect(self.bounds);
    NSString *superviewBoundsString = superview ? NSStringFromCGRect(superview.bounds) : @"nil";
    NSString *superviewClassName = superview ? NSStringFromClass(superview.class) : @"nil";
    NSString *superviewAlphaSignature = superview ? [NSString stringWithFormat:@"%.3f", superview.alpha] : @"nil";
    NSString *superviewHiddenSignature = superview ? (superview.isHidden ? @"1" : @"0") : @"nil";
    NSString *superviewHierarchySignature = [self white_debugSuperviewSignature:superview];
    NSString *signature = [NSString stringWithFormat:@"%@|%.3f|%@|%@|%@|%@|%@|%@",
                           frameString,
                           self.alpha,
                           self.isHidden ? @"1" : @"0",
                           self.window ? @"1" : @"0",
                           superviewClassName,
                           superviewBoundsString,
                           superviewAlphaSignature,
                           superviewHiddenSignature,
                           superviewHierarchySignature];

    NSDate *now = [NSDate date];
    if (!force) {
        if ([signature isEqualToString:self.lastDebugViewStateSignature]) {
            return;
        }
        if (self.lastDebugViewStateLogTime && [now timeIntervalSinceDate:self.lastDebugViewStateLogTime] < WhiteBoardViewDebugLogMinInterval) {
            return;
        }
    }

    self.lastDebugViewStateSignature = signature;
    self.lastDebugViewStateLogTime = now;

    NSString *payload = [NSString stringWithFormat:@"VIEW_STATE: reason=%@, frame=%@, bounds=%@, alpha=%.3f, hidden=%@, opaque=%@, backgroundColor=%@, windowAttached=%@, superviewClass=%@, superviewBounds=%@, superviewAlpha=%@, superviewHidden=%@, superviewHierarchy=%@",
                         reason ?: @"unknown",
                         frameString,
                         boundsString,
                         self.alpha,
                         self.isHidden ? @"YES" : @"NO",
                         self.opaque ? @"YES" : @"NO",
                         self.backgroundColor.description ?: @"nil",
                         self.window ? @"YES" : @"NO",
                         superviewClassName,
                         superviewBoundsString,
                         superview ? [NSString stringWithFormat:@"%.3f", superview.alpha] : @"nil",
                         superview ? (superview.isHidden ? @"YES" : @"NO") : @"nil",
                         [self white_debugSuperviewSummary:superview]];
    payload = [self white_truncatedDebugLogString:payload];
    [self.commonCallbacks logger:@{
        @"[WhiteWKConsole]": payload
    }];
}

- (NSString *)white_truncatedDebugLogString:(NSString *)logString {
    if (!logString || logString.length <= WhiteBoardViewDebugLogMaxLength) {
        return logString ?: @"";
    }

    static NSString *suffix = @" ...(truncated)";
    NSUInteger maxContentLength = WhiteBoardViewDebugLogMaxLength > suffix.length ? (WhiteBoardViewDebugLogMaxLength - suffix.length) : 0;
    if (maxContentLength == 0) {
        return [suffix substringToIndex:MIN(suffix.length, WhiteBoardViewDebugLogMaxLength)];
    }
    return [[logString substringToIndex:maxContentLength] stringByAppendingString:suffix];
}

- (NSString *)white_debugSuperviewSummary:(UIView *)superview {
    if (!superview) {
        return @"level0:nil";
    }

    NSMutableArray<NSString *> *levels = [NSMutableArray array];
    UIView *currentSuperview = superview;
    NSUInteger level = 1;
    while (currentSuperview && level <= WhiteBoardViewDebugLogMaxSuperviewLevels) {
        NSString *className = NSStringFromClass(currentSuperview.class) ?: @"nil";
        NSString *boundsString = NSStringFromCGRect(currentSuperview.bounds);
        [levels addObject:[NSString stringWithFormat:@"level%lu:%@ bounds=%@ alpha=%.3f hidden=%@",
                           (unsigned long)level,
                           className,
                           boundsString,
                           currentSuperview.alpha,
                           currentSuperview.isHidden ? @"YES" : @"NO"]];
        currentSuperview = currentSuperview.superview;
        level += 1;
    }

    if (levels.count == 0) {
        return @"level0:nil";
    }
    if (currentSuperview) {
        [levels addObject:@"... more superviews"];
    }
    return [levels componentsJoinedByString:@" || "];
}

- (NSString *)white_debugSuperviewSignature:(UIView *)superview {
    if (!superview) {
        return @"level0:nil";
    }

    NSMutableArray<NSString *> *levels = [NSMutableArray array];
    UIView *currentSuperview = superview;
    NSUInteger level = 1;
    while (currentSuperview && level <= WhiteBoardViewDebugLogMaxSuperviewLevels) {
        [levels addObject:[NSString stringWithFormat:@"level%lu:%@:%@:%@:%@",
                           (unsigned long)level,
                           NSStringFromClass(currentSuperview.class) ?: @"nil",
                           currentSuperview.isHidden ? @"1" : @"0",
                           [NSString stringWithFormat:@"%.3f", currentSuperview.alpha],
                           NSStringFromCGRect(currentSuperview.bounds)]];
        currentSuperview = currentSuperview.superview;
        level += 1;
    }
    if (currentSuperview) {
        [levels addObject:@"more"];
    }
    return [levels componentsJoinedByString:@"|"];
}

- (void)white_updateDebugViewStateMonitor {
    if (!self.debugViewStateLoggingEnabled) {
        [self white_stopDebugViewStateMonitor];
        return;
    }

    if (self.debugViewStateMonitorTimer) {
        return;
    }

    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    if (!timer) {
        return;
    }
    dispatch_source_set_timer(timer,
                              dispatch_time(DISPATCH_TIME_NOW, (int64_t)(WhiteBoardViewDebugLogMonitorInterval * NSEC_PER_SEC)),
                              (uint64_t)(WhiteBoardViewDebugLogMonitorInterval * NSEC_PER_SEC),
                              (uint64_t)(0.1 * NSEC_PER_SEC));
    __weak typeof(self) weakSelf = self;
    dispatch_source_set_event_handler(timer, ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || !strongSelf.debugViewStateLoggingEnabled) {
            return;
        }
        [strongSelf white_checkVisibilityChange];
    });
    dispatch_resume(timer);
    self.debugViewStateMonitorTimer = timer;
}

- (void)white_stopDebugViewStateMonitor {
    if (self.debugViewStateMonitorTimer) {
        dispatch_source_cancel(self.debugViewStateMonitorTimer);
        self.debugViewStateMonitorTimer = nil;
    }
}

- (NSString *)white_visibilitySignature {
    NSMutableString *sig = [NSMutableString stringWithFormat:@"%@|%.3f",
                            self.isHidden ? @"H" : @"V",
                            self.alpha];
    UIView *ancestor = self.superview;
    NSUInteger level = 0;
    while (ancestor && level < WhiteBoardViewDebugLogMaxSuperviewLevels) {
        [sig appendFormat:@"|%@:%.3f",
         ancestor.isHidden ? @"H" : @"V",
         ancestor.alpha];
        ancestor = ancestor.superview;
        level += 1;
    }
    return [sig copy];
}

- (void)white_checkVisibilityChange {
    NSString *currentSig = [self white_visibilitySignature];
    if ([currentSig isEqualToString:self.lastDebugVisibilitySignature]) {
        return;
    }
    self.lastDebugVisibilitySignature = currentSig;
    [self logDebugViewStateWithReason:@"visibilityChanged" force:YES];
}

#pragma mark - Override
-(void)callHandler:(NSString *)methodName arguments:(NSArray *)args completionHandler:(void (^)(id  _Nullable value))completionHandler
{
    BOOL scoped = [args.firstObject isKindOfClass:NSDictionary.class] && args.firstObject[@"__whiteScope"] != nil;
    if (!scoped && ![methodName isEqualToString:@"sdk.getLifecycle"] && ![methodName hasPrefix:@"_dsb."]) {
        if ([methodName isEqualToString:@"sdk.newWhiteSdk"]) self.whiteSdkInitArgs = args;
        NSNumber *generation = [methodName hasPrefix:@"sdk."] && ![methodName isEqualToString:@"sdk.hasBackgroundImage"] && ![methodName isEqualToString:@"sdk.reloadBackgroundImage"] ? @0 : self.whiteGeneration;
        [self whiteCall:methodName arguments:args generation:generation completion:completionHandler];
        return;
    }
    WhiteCallBridgeCommand *command = [[WhiteCallBridgeCommand alloc] init];
    command.method = methodName;
    if (!args) {
        dispatch_main_async_safe(^ {
            [super callHandler:methodName arguments:args completionHandler:completionHandler];
        });
        command.args = @[];
        [self.recorder receiveCommand:command];
        return ;
    }
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:[args count]];
    for (NSObject *item in args) {
        if ([item isKindOfClass:[NSString class]]) {
            [arr addObject:item];
        } else if ([item isKindOfClass:[NSNumber class]]) {
            [arr addObject:item];
        } else if ([item isKindOfClass:[WhiteObject class]]) {
            [arr addObject:[(WhiteObject *)item jsonDict]];
        } else {
            [arr addObject:([item _white_yy_modelToJSONObject] ? : @"")];
        }
    }
    dispatch_main_async_safe(^ {
        [super callHandler:methodName arguments:arr completionHandler:completionHandler];
    });
    
    command.args = arr;
    [self.recorder receiveCommand:command];
    return ;
}

- (void)setBackgroundColor:(UIColor *)backgroundColor
{
    [super setBackgroundColor:backgroundColor];
    if (self.debugViewStateLoggingEnabled) {
        NSString *payload = [NSString stringWithFormat:@"VIEW_STATE: reason=setBackgroundColor, backgroundColor=%@",
                             self.backgroundColor.description ?: @"nil"];
        [self.commonCallbacks logger:@{
            @"[WhiteWKConsole]": payload
        }];
    }
    
    if (self.room || self.player) {
        CGFloat r;
        CGFloat g;
        CGFloat b;
        CGFloat a;
        
        [backgroundColor getRed:&r green:&g blue:&b alpha:&a];
        
        //fix issue: iOS 10/11 rgb css don's support float
        NSUInteger R = floorf(r * 255.0);
        NSUInteger G = floorf(g * 255.0);
        NSUInteger B = floorf(b * 255.0);
        NSString *js = [NSString stringWithFormat:@"setBackgroundColor(%@, %@, %@)", @(R), @(G), @(B)];
        __weak typeof(self) weakSelf = self;
        [self evaluateJavaScript:js completionHandler:^(id _Nullable result, NSError * _Nullable error) {
            if (!error) {
                weakSelf.opaque = YES;
            }
        }];
    } else {
        self.opaque = NO;
    }
}

-(void)loadInitialResource
{
    [self logDebugViewStateWithReason:@"loadInitialResource" force:YES];
    NSURL *url = [self resourceURL];
    // A distinct recovery URL prevents an intermediate reload document from
    // satisfying the new handshake; application user scripts stay untouched.
    NSString *(^recoveryURL)(NSURL *) = ^NSString *(NSURL *source) {
        NSURLComponents *parts = [NSURLComponents componentsWithURL:source resolvingAgainstBaseURL:NO];
        if (self.whiteRecoveryToken) {
            NSMutableArray *query = [parts.queryItems mutableCopy] ?: [NSMutableArray array];
            [query addObject:[NSURLQueryItem queryItemWithName:@"__whiteNativeRecovery" value:self.whiteRecoveryToken]];
            parts.queryItems = query;
        }
        return parts.URL.absoluteString;
    };
    url = [NSURL URLWithString:recoveryURL(url)];
    if (self.enableHttpsScheme && self.resourceLoader) {
        NSString *bundleId = [NSBundle mainBundle].bundleIdentifier ?: @"localhost";
        NSString *baseURLString = [NSString stringWithFormat:@"https://%@", bundleId];
        NSURL *baseURL = [NSURL URLWithString:recoveryURL([NSURL URLWithString:baseURLString])];
        [self.resourceLoader loadResourceURL:url baseURL:baseURL];
        return;
    }
    [self loadRequest:[NSURLRequest requestWithURL:url]];
}


//#pragma mark - Private Methods
- (NSBundle *)whiteSDKBundle
{
#if SWIFT_PACKAGE
    return SWIFTPM_MODULE_BUNDLE;
#else
    // 1. 脱离 Cocoapods 时，打包成同名 bundle 就可以保证读取一致性
    // 2. 使用字符串，是为了保证使用子类时，self calss 的路径不会变化
    NSBundle *podBundle = [NSBundle bundleWithPath:[[NSBundle bundleForClass:NSClassFromString(@"WhiteBoardView")] pathForResource:@"Whiteboard" ofType:@"bundle"]];
    if (podBundle) {
        return podBundle;
    } else {
        // SPM bundle
        return [NSBundle bundleWithPath:[[NSBundle mainBundle] pathForResource:@"Whiteboard_Whiteboard" ofType:@"bundle"]];
    }
#endif
}

@end

@implementation WhiteScopedBridge
- (NSMethodSignature *)methodSignatureForSelector:(SEL)selector { return [WhiteBoardView instanceMethodSignatureForSelector:selector]; }
- (void)forwardInvocation:(NSInvocation *)invocation {
    if ([self.target whiteCurrent:self.generation]) [invocation invokeWithTarget:self.target];
    else if (invocation.methodSignature.methodReturnLength) { void *zero = calloc(1, invocation.methodSignature.methodReturnLength); [invocation setReturnValue:zero]; free(zero); }
}
- (void)whiteDisconnectRoom:(void (^)(NSError *))settled completion:(void (^)(void))completion {
    WhiteBoardView *target = self.target;
    if (!target) {
        settled(WhiteLifecycleError(@"HostInvalid"));
        if (completion) completion();
        return;
    }
    [target whiteLeave:self.generation roomResult:settled completion:^(NSError *error) {
        if (completion) completion();
    }];
}
- (void)callHandler:(NSString *)method arguments:(NSArray *)args completionHandler:(void (^)(id))completion {
    if (!self.target) { if (completion) completion(WhiteLifecycleFailure(@"HostInvalid")); return; }
    if ([method isEqualToString:@"room.disconnect"] || [method isEqualToString:@"player.stop"]) {
        [self.target whiteLeave:self.generation completion:^(NSError *error) {
            if (completion) completion(error ? WhiteLifecycleFailureWithCode(error.localizedDescription, error.userInfo[@"code"]) : @"{\"closed\":true}");
        }];
        return;
    }
    if (![self.target whiteCurrent:self.generation]) { if (completion) completion(WhiteLifecycleFailure(@"StaleScope")); return; }
    if ([method isEqualToString:@"room.recoverSlideSync"] && completion) {
        completion = [self.target whiteTrackSlideSyncRecovery:self.generation completion:completion];
        if (!completion) return;
    }
    [self.target whiteCall:method arguments:args generation:self.generation completion:completion];
}
- (void)callHandler:(NSString *)method arguments:(NSArray *)args { [self callHandler:method arguments:args completionHandler:nil]; }
- (void)callHandler:(NSString *)method completionHandler:(void (^)(id))completion { [self callHandler:method arguments:nil completionHandler:completion]; }
- (void)evaluateJavaScript:(NSString *)script completionHandler:(void (^)(id, NSError *))completion {
    if (![self.target whiteCurrent:self.generation]) { if (completion) completion(nil, WhiteLifecycleError(@"StaleScope")); return; }
    NSData *data = [NSJSONSerialization dataWithJSONObject:[self.target whiteScope:self.generation] options:0 error:nil];
    NSString *scope = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    [self.target evaluateJavaScript:[NSString stringWithFormat:@"window.__whiteRunScoped(%@,function(){%@})", scope, script] completionHandler:completion];
}
@end
