"""Execute production recovery, scoped dispatch and invalidation methods on Foundation.

This probes Native callback settlement without a WKWebView or physical renderer.
"""
from pathlib import Path
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
host_source = (repo / 'Whiteboard/Classes/Displayer/WhiteBoardView.m').read_text()
room_source = (repo / 'Whiteboard/Classes/Room/WhiteRoom.m').read_text()
sdk_source = (repo / 'Whiteboard/Classes/SDK/WhiteSDK.m').read_text()


def method(source, signature):
    start = source.index(signature)
    opening = source.index('{', start)
    depth = 1
    index = opening + 1
    while depth:
        if source[index] == '{':
            depth += 1
        elif source[index] == '}':
            depth -= 1
        index += 1
    return source[start:index]


host_implementation = host_source[host_source.index('@implementation WhiteBoardView'):]
host_methods = '\n'.join(method(host_implementation, signature) for signature in [
    '- (BOOL)whiteCurrent:', '- (NSDictionary *)whiteScope:',
    '- (void (^)(id))whiteTrackSlideSyncRecovery:', '- (void)whiteCall:',
    '- (void)whiteInvalidate', '- (void)whiteDestroy',
    '- (void)whiteNotifySlideSyncRecoveries:',
    '- (void)whiteLeave:(NSNumber *)generation completion:', '- (void)whiteFinishLeave:',
    '- (void)whiteContinueAfterFailedLeave:', '- (NSNumber *)whiteBeginWithCancellation:',
    '- (NSNumber *)whiteBeginCreation:', '- (BOOL)whiteComplete:',
    '- (void)whiteFinishPreparation:', '- (void)whiteCancelPreparation',
    '- (void)whiteRecoverNavigation',
    '- (void)whitePrepareConfiguration:(NSDictionary *)configuration timeout:(NSTimeInterval)timeout completion:',
    '- (void)whitePrepareConfiguration:(NSDictionary *)configuration timeout:(NSTimeInterval)timeout admitted:',
])
proxy = method(host_source[host_source.index('@implementation WhiteScopedBridge'):],
               '- (void)callHandler:')
recovery = method(room_source, '- (void)recoverSlideSync:')
failure = host_source[host_source.index('static NSDictionary *WhiteSlideSyncRecoveryInvalidated'):]
failure = failure[:failure.index('\n}') + 2]
lifecycle_failure = host_source[host_source.index('static id WhiteLifecycleFailure'):]
lifecycle_failure = lifecycle_failure[:lifecycle_failure.index('\n}') + 2]

fixture = r'''
#import <Foundation/Foundation.h>
#import <dispatch/dispatch.h>
#define dispatch_main_async_safe(block) if ([NSThread isMainThread]) { block(); } else { dispatch_async(dispatch_get_main_queue(), block); }
NSString * const WhiteConstErrorDomain = @"WhiteSDK";
NSString * const WhiteSlideSyncRecoveryErrorCodeKey = @"code";
static NSError *WhiteLifecycleError(NSString *message) {
 return [NSError errorWithDomain:@"WhiteLifecycle" code:-1100 userInfo:@{NSLocalizedDescriptionKey:message}];
}
__LIFECYCLE_FAILURE__
__INVALIDATED_FAILURE__
static NSMapTable *WhiteOwners(void) {
 static NSMapTable *owners; static dispatch_once_t once;
 dispatch_once(&once, ^{ owners=[NSMapTable strongToWeakObjectsMapTable]; }); return owners;
}
@interface WhiteCommonCallbacks : NSObject
- (void)logger:(NSDictionary *)event;
@end
@implementation WhiteCommonCallbacks
- (void)logger:(NSDictionary *)event {}
@end
@interface WhiteBoardView : NSObject
@property BOOL whiteInvalid, whiteDestroyed, whitePrepared, whiteCloseCompleted, whiteSupportsIllusionQueueLength;
@property NSUInteger whiteDocumentEpoch;
@property (copy) NSString *whiteState, *whiteDocument, *whiteIdentity;
@property (strong) NSNumber *whiteGeneration;
@property (copy) void (^whitePending)(NSError *);
@property (strong) NSMutableArray *whiteReady, *whiteCloseCallbacks, *responses;
@property (strong) NSMutableDictionary *whiteSlideSyncRecoveries;
@property (strong) NSArray *whiteSdkInitArgs;
@property (strong) id whiteReplacement;
@property (strong) WhiteCommonCallbacks *commonCallbacks;
@property (strong) NSError *whiteCloseError;
@property BOOL failDispatch;
@property BOOL whiteNavigationInvalid;
@property NSUInteger whitePreparationEpoch, whiteSetupCount, handshakeEpoch;
@property NSTimeInterval whitePreparationElapsed, whitePreparationStarted, whiteRecoveryDeadline;
@property (copy) NSString *whiteRetiredDocument, *whiteRecoveryToken;
@property (copy) NSDictionary *whitePreparationConfiguration;
@property (strong) NSMutableArray *whitePreparationWaiters;
- (BOOL)whiteCurrent:(NSNumber *)generation;
- (void)whiteCall:(NSString *)method arguments:(NSArray *)args generation:(NSNumber *)generation completion:(void (^)(id))completion;
- (void (^)(id))whiteTrackSlideSyncRecovery:(NSNumber *)generation completion:(void (^)(id))completion;
- (void)whiteInvalidate;
- (void)whiteDestroy;
- (void)whiteLeave:(NSNumber *)generation completion:(void (^)(NSError *))completion;
@end
@implementation WhiteBoardView
- (instancetype)init {
 if ((self=[super init])) {
  self.whiteState=@"active";self.whiteDocument=@"document";self.whiteGeneration=@1;
  self.whiteReady=[NSMutableArray new];self.responses=[NSMutableArray new];
 }return self;
}
- (void)whiteLogPreload:(NSString *)event {}
- (void)resetCallInfoList {}
- (void)loadInitialResource {}
- (void)whiteHandshake:(BOOL)restore { self.handshakeEpoch=self.whiteDocumentEpoch; }
- (void)whiteFinishReplacement:(id)replacement error:(NSError *)error {}
- (void)callHandler:(NSString *)method arguments:(NSArray *)args completionHandler:(void (^)(id))completion {
 if(self.failDispatch)[NSException raise:@"Transport" format:@"DispatchFailure"];
 NSNumber *generation=[method isEqualToString:@"sdk.newWhiteSdk"] ? @0 : self.whiteGeneration;
 NSCAssert([args.firstObject[@"__whiteScope"] isEqual:[self whiteScope:generation]],@"actual scope marker");
 if(completion)[self.responses addObject:[completion copy]];
}
__HOST_METHODS__
@end
@interface WhiteScopedBridge : NSObject
@property (weak) WhiteBoardView *target;
@property (strong) NSNumber *generation;
- (void)callHandler:(NSString *)method arguments:(NSArray *)args completionHandler:(void (^)(id))completion;
@end
@implementation WhiteScopedBridge
__PROXY_METHOD__
@end
@interface WhiteRoom : NSObject
@property (strong) WhiteScopedBridge *bridge;
- (void)recoverSlideSync:(NSString *)appId slideId:(NSString *)slideId completionHandler:(void (^)(NSError *))completion;
@end
@implementation WhiteRoom
__RECOVERY_METHOD__
@end
@interface WhiteSDK : NSObject
@property (strong) WhiteBoardView *bridge;
@property (copy) NSDictionary *initializationConfiguration;
- (void)prepareWithCompletionHandler:(void (^)(NSError *))completion;
@end
@implementation WhiteSDK
- (void)whiteObservePreload {}
__SDK_PREPARE_METHODS__
@end
static void drainMainQueue(void) {
 __block BOOL done=NO;dispatch_async(dispatch_get_main_queue(),^{done=YES;});
 NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:2];
 while(!done && deadline.timeIntervalSinceNow>0) [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:deadline];
 NSCAssert(done,@"main queue drained");
}
static WhiteRoom *room(WhiteBoardView *host) {
 WhiteScopedBridge *proxy=[WhiteScopedBridge new];proxy.target=host;proxy.generation=host.whiteGeneration;
 WhiteRoom *value=[WhiteRoom new];value.bridge=proxy;return value;
}
static void respond(WhiteBoardView *host, NSUInteger index, id value) {
 void (^reply)(id)=host.responses[index];reply(@{@"scope":@{@"documentId":@"document",@"generation":@1},@"value":value});
}
int main(void) { @autoreleasepool {
 {
  WhiteBoardView *host=[WhiteBoardView new];WhiteRoom *r=room(host);__block NSUInteger calls=0;
  [r recoverSlideSync:@"app" slideId:@"slide" completionHandler:^(NSError *e){NSCAssert(!e,@"normal success");calls++;}];
  NSCAssert(host.whiteSlideSyncRecoveries.count==1,@"registered before dispatch");
  respond(host,0,@{});respond(host,0,@{});[host whiteDestroy];
  NSCAssert(calls==1 && host.whiteSlideSyncRecoveries.count==0,@"success exactly once, no retained completion");
 }
 {
  WhiteBoardView *host=[WhiteBoardView new];WhiteRoom *r=room(host);__block NSUInteger calls=0;
  [r recoverSlideSync:@"app" slideId:@"slide" completionHandler:^(NSError *e){
   NSCAssert([e.userInfo[WhiteSlideSyncRecoveryErrorCodeKey] isEqual:@"RESOURCE_ERROR"],@"Bridge string code");calls++;
  }];
  respond(host,0,@{@"__error":@{@"code":@"RESOURCE_ERROR",@"message":@"HTTP 503"}});[host whiteInvalidate];
  NSCAssert(calls==1 && host.whiteSlideSyncRecoveries.count==0,@"normal failure clears registration");
 }
 for(NSUInteger mode=0;mode<2;mode++) {
  WhiteBoardView *host=[WhiteBoardView new];WhiteRoom *r=room(host);__block NSUInteger calls=0;
  for(NSUInteger i=0;i<2;i++)[r recoverSlideSync:@"app" slideId:@"slide" completionHandler:^(NSError *e){
   NSCAssert([e.userInfo[WhiteSlideSyncRecoveryErrorCodeKey] isEqual:@"SLIDE_SYNC_RECOVERY_INSTANCE_INVALIDATED"],@"renderer exit ends recovery");calls++;
  }];
  if(mode==0)[host whiteDestroy];else[host whiteInvalidate];
  NSCAssert(calls==0 && host.whiteSlideSyncRecoveries.count==0,@"remove pending recovery before deferred notification");
  respond(host,0,@{});respond(host,1,@{});[host whiteDestroy];
  drainMainQueue();
  NSCAssert(calls==2,@"late responses and repeated destroy ignored");
 }
 {
  WhiteBoardView *host=[WhiteBoardView new];WhiteRoom *r=room(host);host.failDispatch=YES;__block NSUInteger calls=0;
  [r recoverSlideSync:@"app" slideId:@"slide" completionHandler:^(NSError *e){
   NSCAssert([e.userInfo[WhiteSlideSyncRecoveryErrorCodeKey] isEqual:@"SLIDE_SYNC_RECOVERY_FAILED"],@"existing thrown dispatch failure");calls++;
  }];[host whiteDestroy];
  NSCAssert(calls==1 && host.whiteSlideSyncRecoveries.count==0,@"dispatch throw cleans registry");
 }
 {
  WhiteBoardView *host=[WhiteBoardView new];__block NSUInteger calls=0;
  host.whiteInvalid=YES;
  id tracked=[host whiteTrackSlideSyncRecovery:@1 completion:^(id value){
   NSCAssert([value[@"__error"][@"code"] isEqual:@"SLIDE_SYNC_RECOVERY_INSTANCE_INVALIDATED"],@"late registration fails immediately");calls++;
  }];NSCAssert(!tracked && calls==1 && host.whiteSlideSyncRecoveries.count==0,@"no registration on invalid host");
 }
 {
  WhiteBoardView *host=[WhiteBoardView new];WhiteRoom *r=room(host);
  WhiteSDK *sdk=[WhiteSDK new];sdk.bridge=host;sdk.initializationConfiguration=@{@"appIdentifier":@"fixture"};
  __block NSUInteger recoveryCalls=0,prepareCalls=0;
  [r recoverSlideSync:@"app" slideId:@"slide" completionHandler:^(NSError *error){
   NSCAssert([error.userInfo[WhiteSlideSyncRecoveryErrorCodeKey] isEqual:@"SLIDE_SYNC_RECOVERY_INSTANCE_INVALIDATED"],@"old recovery invalidated");
   recoveryCalls++;
   [sdk prepareWithCompletionHandler:^(NSError *failure){NSCAssert(!failure,@"new preparation is not rejected by old cleanup");prepareCalls++;}];
  }];
  host.whiteNavigationInvalid=YES;
  [host whiteInvalidate];
  NSCAssert(recoveryCalls==0,@"business callback is outside the invalidation stack");
  NSUInteger invalidatedEpoch=host.whiteDocumentEpoch;
  respond(host,0,@{});drainMainQueue();
  NSCAssert(recoveryCalls==1 && prepareCalls==0,@"prepare is waiting for its own handshake");
  NSCAssert(host.handshakeEpoch==host.whiteDocumentEpoch && host.whiteDocumentEpoch==invalidatedEpoch+1,@"new handshake epoch survives old teardown");
  host.whiteDocument=@"replacement";
  NSArray *ready=host.whiteReady.copy;[host.whiteReady removeAllObjects];
  for(void (^work)(void) in ready)work();
  void (^complete)(id)=host.responses.lastObject;
  complete(@{@"scope":@{@"documentId":@"replacement",@"generation":@0},@"value":@"{}"});
  NSCAssert(prepareCalls==1 && host.whitePrepared,@"new public SDK preparation succeeds");
 }
 {
  WhiteBoardView *host=[WhiteBoardView new];WhiteRoom *r=room(host);__block NSUInteger calls=0,leaves=0;
  [r recoverSlideSync:@"app" slideId:@"slide" completionHandler:^(NSError *error){
   NSCAssert([error.userInfo[WhiteSlideSyncRecoveryErrorCodeKey] isEqual:@"SLIDE_SYNC_RECOVERY_CANCELLED"],@"room close cancels old recovery");calls++;
  }];
  [host whiteLeave:@1 completion:^(NSError *error){NSCAssert(!error,@"normal leave");leaves++;}];
  NSCAssert(calls==0 && host.whiteSlideSyncRecoveries.count==0,@"remove before deferred close notification");
  respond(host,1,@"{}");respond(host,0,@{});drainMainQueue();
  NSCAssert(calls==1 && leaves==1,@"close and recovery each complete once");
  respond(host,0,@{});[host whiteDestroy];drainMainQueue();NSCAssert(calls==1,@"late old success ignored after leave");
 }
 {
  WhiteBoardView *host=[WhiteBoardView new];WhiteRoom *old=room(host);__block NSUInteger cancelled=0,current=0;
  [old recoverSlideSync:@"app" slideId:@"slide" completionHandler:^(NSError *error){
   NSCAssert([error.userInfo[WhiteSlideSyncRecoveryErrorCodeKey] isEqual:@"SLIDE_SYNC_RECOVERY_CANCELLED"],@"retired room recovery cancelled");cancelled++;
  }];
  [host whiteLeave:@1 completion:nil];
  [host whiteFinishLeave:@1 value:WhiteLifecycleFailure(@"LeaveTimeout")];
  NSCAssert([host.whiteCloseError.localizedDescription isEqual:@"LeaveTimeout"],@"native close timeout");
  [host whiteContinueAfterFailedLeave:@1 error:host.whiteCloseError];
  NSNumber *generation=[host whiteBeginWithCancellation:^(NSError *error){NSCAssert(!error,@"new room remains current");}];
  NSCAssert([host whiteComplete:generation success:YES],@"replacement room active");
  WhiteRoom *replacement=room(host);
  [replacement recoverSlideSync:@"replacement-app" slideId:@"replacement-slide" completionHandler:^(NSError *error){NSCAssert(!error,@"new room recovery succeeds");current++;}];
  respond(host,0,@{});drainMainQueue();
  NSCAssert(cancelled==1 && current==0,@"old reply cannot finish replacement recovery");
  void (^finish)(id)=host.responses.lastObject;
  finish(@{@"scope":@{@"documentId":@"document",@"generation":generation},@"value":@"{}"});
  NSCAssert(current==1 && host.whiteSlideSyncRecoveries.count==0,@"only current room succeeds");
 }
 puts("PASS 9 production Objective-C recovery settlement cases (including leave and replacement)");
 }return 0;}
'''
fixture = fixture.replace('__INVALIDATED_FAILURE__', failure).replace('__LIFECYCLE_FAILURE__', lifecycle_failure).replace('__HOST_METHODS__', host_methods).replace('__PROXY_METHOD__', proxy).replace('__RECOVERY_METHOD__', recovery)
fixture = fixture.replace('__SDK_PREPARE_METHODS__', method(sdk_source, '- (void)prepareWithCompletionHandler:') + '\n' + method(sdk_source, '- (void)prepareWithTimeout:'))
with tempfile.TemporaryDirectory(prefix='whiteboard-slide-sync-recovery-') as directory:
    source = Path(directory) / 'test.m'
    source.write_text(fixture)
    binary = Path(directory) / 'test'
    subprocess.run(['xcrun', 'clang', '-fobjc-arc', '-fblocks', '-Wno-incompatible-pointer-types',
                    '-framework', 'Foundation', str(source), '-o', str(binary)], check=True)
    subprocess.run([str(binary)], check=True)
