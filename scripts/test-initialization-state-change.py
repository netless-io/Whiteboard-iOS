"""Execute the production DTO and callback handler on Foundation (not device E2E)."""
from pathlib import Path
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
base = repo / 'Whiteboard/Classes/Displayer'
header = (base / 'WhiteCommonCallbacks.h').read_text()
source = (base / 'WhiteCommonCallbacks.m').read_text()
dto_header = header[header.index('@interface WhiteInitializationStateChangeEvent'):header.index('/** Optional constructor')]
dto = source[source.index('@implementation WhiteInitializationStateChangeEvent'):source.index('@implementation WhitePreloadResult')]
handler = source[source.index('- (NSString *)initializationStateChange:'):source.index('- (NSString *)unifiedPageStateChange:')]
fixture = r'''
@protocol WhiteCommonCallbackDelegate <NSObject>
- (void)onInitializationStateChange:(WhiteInitializationStateChangeEvent *)event;
@end
@interface WhiteCommonCallbacks : NSObject
@property (weak) id<WhiteCommonCallbackDelegate> delegate;
- (NSString *)initializationStateChange:(NSDictionary *)info;
@end
@implementation WhiteCommonCallbacks
HANDLER
@end
@interface Listener : NSObject <WhiteCommonCallbackDelegate>
@property NSUInteger calls;
@property BOOL throwing;
@property (strong) WhiteInitializationStateChangeEvent *event;
@end
@implementation Listener
- (void)onInitializationStateChange:(WhiteInitializationStateChangeEvent *)event {
 NSCAssert(NSThread.isMainThread,@"UI delivery"); self.calls++;self.event=event;
 if(self.throwing)[NSException raise:@"observer" format:@"host exception"];
}
@end
int main(void) { @autoreleasepool {
 NSMutableDictionary *wire=[@{@"schemaVersion":@1,@"attemptId":@"join-1",@"eventId":@"join-1:5",
 @"stage":@"slideInit",@"status":@"success",@"clockDomain":@"js:performance",@"source":@"slide",
 @"roomUUID":@"room",@"sdkVersion":@"test",@"sourceEpochMs":@1790000000000.25,@"sourceMonoMs":@123.125,
 @"appId":@"slide-1",@"appGeneration":@2,@"setupCause":@"rebuild",@"initialSnapshotId":@"snapshot-1"} mutableCopy];
 NSData *json=[NSJSONSerialization dataWithJSONObject:wire options:0 error:nil];
 NSDictionary *roundtrip=[NSJSONSerialization JSONObjectWithData:json options:0 error:nil];
 WhiteCommonCallbacks *callbacks=[WhiteCommonCallbacks new];Listener *listener=[Listener new];callbacks.delegate=listener;
 [callbacks initializationStateChange:roundtrip];
 NSCAssert(listener.calls==1&&listener.event.sourceMonoMs==123.125,@"source clock preserved");
 NSCAssert(listener.event.nativeReceivedMonoMs>0&&[listener.event.appGeneration isEqual:@2],@"reception clock and identity");
 NSCAssert(!listener.event.reasonCode&&[listener.event.initialSnapshotId isEqual:@"snapshot-1"],@"optional fields");
 for(id invalid in @[@2,@"1",NSNull.null]) {
  wire[@"schemaVersion"]=invalid;[callbacks initializationStateChange:wire];
 }
 NSCAssert(listener.calls==1,@"invalid schemas ignored");wire[@"schemaVersion"]=@1;
 wire[@"sourceMonoMs"]=@"123";[callbacks initializationStateChange:wire];
 NSCAssert(listener.calls==1,@"clock must be numeric");wire[@"sourceMonoMs"]=@123.125;
 listener.throwing=YES;[callbacks initializationStateChange:wire];
 NSCAssert(listener.calls==2,@"observer exceptions contained");
 callbacks.delegate=nil;[callbacks initializationStateChange:wire];
 puts("PASS actual Objective-C initialization DTO JSON, source clocks, schema rejection and observer exception isolation");
}return 0;}
'''.replace('HANDLER', handler)
with tempfile.TemporaryDirectory(prefix='wb488-ios-unit-') as directory:
    file = Path(directory) / 'test.m'
    file.write_text('#import <Foundation/Foundation.h>\n#import <math.h>\n' + dto_header + dto + fixture)
    binary = Path(directory) / 'test'
    subprocess.run(['clang', '-fobjc-arc', '-framework', 'Foundation', str(file), '-o', str(binary)], check=True)
    subprocess.run([str(binary)], check=True)
