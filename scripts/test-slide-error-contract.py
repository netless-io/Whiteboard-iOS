"""Compile and execute the production Slide-error dispatch branch on Foundation."""
from pathlib import Path
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
source = (repo / 'Whiteboard/Classes/Displayer/WhiteCommonCallbacks.m').read_text()
start = source.index('    if (dict && [dict[@"type"] isEqualToString:@"@slide/_error_"])')
end = source.index('    if ([dict[@"name"] isEqualToString:@"backgroundImageLoad"]', start)
branch = source[start:end]
helpers = source[source.index('static NSString *WhiteSlideAppId'):source.index('@implementation WhiteRoomInitializationProgressEvent')]
render = source[source.index('- (NSString *)slideRenderStart:'):source.index('- (NSString *)slidePageStateChanged:')]
fixture = r'''
#import <Foundation/Foundation.h>
#import <math.h>
#import "WhiteSlideDelegate.h"
HELPERS
@interface WhiteCommonCallbacks : NSObject
@property (weak) id<WhiteSlideDelegate> slideDelegate;
- (NSString *)postMessage:(NSDictionary *)dict;
@end
@implementation WhiteCommonCallbacks
RENDER
- (NSString *)postMessage:(NSDictionary *)dict { BRANCH return @""; }
@end
@interface Listener : NSObject <WhiteSlideDelegate>
@property (copy) NSString *type;
@property (copy) NSString *message;
@property (copy) NSString *identifier;
@property NSInteger index;
@property NSUInteger calls;
@end
@implementation Listener
- (void)onSlideError:(WhiteSlideErrorType)type errorMessage:(NSString *)message slideId:(NSString *)identifier slideIndex:(NSInteger)index {
 self.type=type;self.index=index;self.calls++;
 self.message=message;self.identifier=identifier;
}
@end
@interface RenderListener : Listener
@property (copy) NSString *window;
@property NSUInteger starts;
@property NSUInteger ends;
@end
@implementation RenderListener
- (void)onSlideRenderStart:(NSString *)appId pageIndex:(NSInteger)pageIndex {
 self.starts++; self.window=appId; self.index=pageIndex;
}
- (void)onSlideRenderEnd:(NSString *)appId pageIndex:(NSInteger)pageIndex {
 self.ends++; self.window=appId; self.index=pageIndex;
}
- (void)onSlideError:(WhiteSlideErrorType)type errorMessage:(NSString *)message slideId:(NSString *)identifier slideIndex:(NSInteger)index appId:(NSString *)appId {
 self.window=appId; self.index=index;
}
@end
static void emit(WhiteCommonCallbacks *receiver, NSDictionary *input) {
 NSData *json=[NSJSONSerialization dataWithJSONObject:input options:0 error:nil];
 NSCAssert(json!=nil,@"actual valid JSON");
 [receiver postMessage:[NSJSONSerialization JSONObjectWithData:json options:0 error:nil]];
}
int main(void) { @autoreleasepool {
 WhiteCommonCallbacks *receiver=[WhiteCommonCallbacks new];Listener *listener=[Listener new];receiver.slideDelegate=listener;
 NSMutableDictionary *wire=[@{@"type":@"@slide/_error_",@"errorType":@"RESOURCE_ERROR",@"errorMsg":@"render failed",@"slideId":@"slide-id"} mutableCopy];
 emit(receiver,wire);NSCAssert(listener.index==-1,@"missing index");
 for(id value in @[NSNull.null,@YES,@NO,@"0",@"2",@1.5,@-1,@-2,@2147483648LL]) {
  wire[@"slideIndex"]=value;emit(receiver,wire);NSCAssert(listener.index==-1,@"invalid index");
 }
 for(NSNumber *value in @[@0,@1,@2,@2147483647]) {
  wire[@"slideIndex"]=value;emit(receiver,wire);NSCAssert(listener.index==value.integerValue,@"valid index preserved");
 }
 for(NSString *value in @[@"RESOURCE_ERROR",@"RUNTIME_ERROR",@"RUNTIME_WARN",@"CANVAS_CRASH",@"UNKNOWN"]) {
  wire[@"errorType"]=value;emit(receiver,wire);NSCAssert([listener.type isEqual:value],@"known type preserved");
 }
 for(id value in @[NSNull.null,@"NEW_ERROR",@"",@YES,@123]) {
  wire[@"errorType"]=value;emit(receiver,wire);NSCAssert([listener.type isEqual:@"UNKNOWN"],@"unknown type normalized");
 }
 [wire removeObjectForKey:@"errorType"];emit(receiver,wire);NSCAssert([listener.type isEqual:@"UNKNOWN"],@"missing type");
 NSCAssert(listener.calls==25,@"all JSON scenarios reached real dispatch");
 NSCAssert([listener.message isEqual:@"render failed"] && [listener.identifier isEqual:@"slide-id"], @"valid text preserved");
 for(id value in @[NSNull.null,@123,@YES,@[],@{}]) {
  wire[@"errorMsg"]=value;wire[@"slideId"]=value;emit(receiver,wire);
  NSCAssert([listener.message isEqual:@""] && [listener.identifier isEqual:@""],@"non-string values normalized");
 }
 [wire removeObjectForKey:@"errorMsg"];wire[@"slideId"]=@"slide-id";emit(receiver,wire);
 NSCAssert([listener.message isEqual:@""] && [listener.identifier isEqual:@"slide-id"],@"missing error text normalized");
 wire[@"errorMsg"]=@"render failed";[wire removeObjectForKey:@"slideId"];emit(receiver,wire);
 NSCAssert([listener.message isEqual:@"render failed"] && [listener.identifier isEqual:@""],@"missing slide ID normalized");
 puts("PASS 32 production Objective-C Slide-error JSON scenarios");
 RenderListener *renderListener=[RenderListener new];receiver.slideDelegate=renderListener;
 NSDictionary *event=@{@"appId":@"window-a",@"pageIndex":@1};
 [receiver slideRenderStart:event]; [receiver slideRenderEnd:event];
 for(id value in @[NSNull.null,@YES,@NO,@"2",@1.5,@0,@-1,@2147483648LL]) {
  [receiver slideRenderStart:@{@"appId":@"window-a",@"pageIndex":value}];
 }
 [receiver slideRenderEnd:@{@"appId":@" ",@"pageIndex":@2}];
 NSCAssert(renderListener.starts==1 && renderListener.ends==1 && renderListener.index==1 && [renderListener.window isEqual:@"window-a"],@"only valid render events delivered");
 wire[@"appId"]=@"window-b"; wire[@"slideIndex"]=@2; emit(receiver,wire);
 NSCAssert([renderListener.window isEqual:@"window-b"] && renderListener.index==2 && !renderListener.calls,@"window-aware selector takes precedence");
 [wire removeObjectForKey:@"appId"]; emit(receiver,wire);
 NSCAssert(!renderListener.window && !renderListener.calls,@"unknown window remains nil");
 puts("PASS render callbacks and window-aware error dispatch");
}return 0;}
'''.replace('BRANCH', branch).replace('HELPERS', helpers).replace('RENDER', render)
with tempfile.TemporaryDirectory(prefix='whiteboard-slide-error-') as directory:
    file = Path(directory) / 'test.m'
    file.write_text(fixture)
    binary = Path(directory) / 'test'
    sdk = repo / 'Whiteboard/Classes/SDK'
    subprocess.run(['clang', '-fobjc-arc', '-framework', 'Foundation', '-I', str(sdk),
                    str(file), str(sdk / 'WhiteSlideDelegate.m'), '-o', str(binary)], check=True)
    subprocess.run([str(binary)], check=True)
