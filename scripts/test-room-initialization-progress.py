"""Execute the production DTO and callback handler on Foundation (not device E2E)."""
from pathlib import Path
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
base = repo / 'Whiteboard/Classes/Displayer'
header = (base / 'WhiteCommonCallbacks.h').read_text()
source = (base / 'WhiteCommonCallbacks.m').read_text()
dto_header = header[header.index('@interface WhiteRoomInitializationProgressEvent'):header.index('/** Optional constructor')]
dto = source[source.index('@implementation WhiteRoomInitializationProgressEvent'):source.index('@implementation WhitePreloadResult')]
handler = source[source.index('- (NSString *)roomInitializationProgress:'):source.index('- (NSString *)unifiedPageStateChange:')]
fixture = r'''
@protocol WhiteCommonCallbackDelegate <NSObject>
- (void)onRoomInitializationProgress:(WhiteRoomInitializationProgressEvent *)event;
@end
@interface WhiteCommonCallbacks : NSObject
@property (weak) id<WhiteCommonCallbackDelegate> delegate;
- (NSString *)roomInitializationProgress:(NSDictionary *)info;
@end
@implementation WhiteCommonCallbacks
HANDLER
@end
@interface Listener : NSObject <WhiteCommonCallbackDelegate>
@property NSUInteger calls;
@property BOOL throwing;
@property (strong) WhiteRoomInitializationProgressEvent *event;
@end
@implementation Listener
- (void)onRoomInitializationProgress:(WhiteRoomInitializationProgressEvent *)event {
 NSCAssert(NSThread.isMainThread,@"UI delivery"); self.calls++;self.event=event;
 if(self.throwing)[NSException raise:@"observer" format:@"host exception"];
}
@end
int main(void) { @autoreleasepool {
 NSMutableDictionary *wire=[@{@"roomUUID":@"room",@"stage":@"slideInit",@"status":@"success",
 @"timestamp":@1790000000000.25,@"elapsedMs":@123.125,@"nativeElapsedMs":@138.625,
 @"appId":@"slide-1",@"appGeneration":@2,@"setupCause":@"rebuild",@"initialSnapshotId":@"snapshot-1"} mutableCopy];
 NSData *json=[NSJSONSerialization dataWithJSONObject:wire options:0 error:nil];
 NSDictionary *roundtrip=[NSJSONSerialization JSONObjectWithData:json options:0 error:nil];
 WhiteCommonCallbacks *callbacks=[WhiteCommonCallbacks new];Listener *listener=[Listener new];callbacks.delegate=listener;
 [callbacks roomInitializationProgress:roundtrip];
 NSCAssert(listener.calls==1&&listener.event.elapsedMs==123.125,@"source elapsed preserved");
 NSCAssert(listener.event.nativeElapsedMs==138.625&&[listener.event.appGeneration isEqual:@2],@"T0 elapsed and identity");
 NSCAssert(!listener.event.reasonCode&&[listener.event.initialSnapshotId isEqual:@"snapshot-1"],@"optional fields");
 for(NSString *key in @[@"timestamp",@"elapsedMs",@"nativeElapsedMs"]) {
  id original=wire[key];
  for(id invalid in @[@"123",@YES,NSNull.null]) { wire[key]=invalid;[callbacks roomInitializationProgress:wire]; }
  [wire removeObjectForKey:key];[callbacks roomInitializationProgress:wire];wire[key]=original;
 }
 wire[@"status"]=@"skipped";[callbacks roomInitializationProgress:wire];
 wire[@"status"]=@"start";wire[@"stage"]=@"appliancePluginInit";[callbacks roomInitializationProgress:wire];
 NSCAssert(listener.calls==1,@"invalid fields and statuses ignored");wire[@"stage"]=@"slideInit";wire[@"status"]=@"success";
 listener.throwing=YES;[callbacks roomInitializationProgress:wire];
 NSCAssert(listener.calls==2,@"observer exceptions contained");
 callbacks.delegate=nil;[callbacks roomInitializationProgress:wire];
 puts("PASS actual Objective-C initialization DTO JSON, source durations, field rejection and observer exception isolation");
}return 0;}
'''.replace('HANDLER', handler)
with tempfile.TemporaryDirectory(prefix='wb488-ios-unit-') as directory:
    file = Path(directory) / 'test.m'
    file.write_text('#import <Foundation/Foundation.h>\n#import <math.h>\n' + dto_header + dto + fixture)
    binary = Path(directory) / 'test'
    subprocess.run(['clang', '-fobjc-arc', '-framework', 'Foundation', str(file), '-o', str(binary)], check=True)
    subprocess.run([str(binary)], check=True)
