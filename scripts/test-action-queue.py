"""Compile and execute the production queue event decoder and delegate delivery."""
from pathlib import Path
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
base = repo / "Whiteboard" / "Classes" / "Room"
source = (base / "WhiteRoomCallbacks.m").read_text()
decoder = source[source.index("static NSNumber *WhiteQueueInteger"):source.index("+ (WhiteRoomPhase)convertRoomPhaseFromString")]

room_source = (base / "WhiteRoom.m").read_text()
query_start = room_source.index("- (void)getIllusionQueueLengthWithCompletionHandler:")
query_end = room_source.index("- (void)getRoomPhaseWithResult:", query_start)
query = room_source[query_start:query_end]
config_source = (base / "WhiteRoomConfig.m").read_text()
bool_line = next(line for line in config_source.splitlines() if 'dic[@"enableActionFrameResult"]' in line)

fixture = r'''
#import "WhiteRoomCallbacks.h"
#import <math.h>
DECODER
@end

@interface WhiteRoomCallbacks (TestEntry)
- (NSString *)fireIllusionQueuePressure:(NSString *)json;
- (NSString *)fireActionQueueError:(NSString *)json;
- (NSString *)fireActionFrameResult:(NSString *)json;
@end

@interface Listener : NSObject <WhiteRoomCallbackDelegate>
@property (strong) WhiteIllusionQueuePressureEvent *pressure;
@property (strong) WhiteActionQueueErrorEvent *errorEvent;
@property (strong) WhiteActionFrameResultEvent *frame;
@end
@implementation Listener
- (void)onIllusionQueuePressure:(WhiteIllusionQueuePressureEvent *)event { self.pressure = event; }
- (void)onActionQueueError:(WhiteActionQueueErrorEvent *)event { self.errorEvent = event; }
- (void)onActionFrameResult:(WhiteActionFrameResultEvent *)event { self.frame = event; }
@end

static NSString *WhiteConstErrorDomain = @"WhiteTest";
@interface QueryBridge : NSObject
@property (strong) id result;
@property NSUInteger calls;
- (void)callHandler:(NSString *)method completionHandler:(void (^)(id))complete;
@end
@implementation QueryBridge
- (void)callHandler:(NSString *)method completionHandler:(void (^)(id))complete {
    NSCAssert([method isEqual:@"room.getIllusionQueueLength"], @"wire method");
    self.calls++;
    complete(self.result);
}
@end

@interface QueryRoom : NSObject
@property (strong) QueryBridge *bridge;
- (void)getIllusionQueueLengthWithCompletionHandler:(void (^)(NSNumber *, NSError *))completionHandler;
@end
@implementation QueryRoom
QUERY_IMPL
@end

@interface JoinOptions : NSObject
@property BOOL enableActionFrameResult;
- (NSString *)json;
@end
@implementation JoinOptions
- (NSString *)json {
    NSMutableDictionary *dic = [NSMutableDictionary dictionary];
BOOL_LINE
    NSData *data = [NSJSONSerialization dataWithJSONObject:dic options:0 error:nil];
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}
@end

int main(void) {
    @autoreleasepool {
        QueryRoom *room = [QueryRoom new];
        room.bridge = [QueryBridge new];
        [room getIllusionQueueLengthWithCompletionHandler:nil];
        NSCAssert(room.bridge.calls == 0, @"nil completion skips dispatch");
        room.bridge.result = @0;
        [room getIllusionQueueLengthWithCompletionHandler:^(NSNumber *length, NSError *error) {
            NSCAssert([length isEqual:@0] && !error, @"zero queue length");
        }];
        for (id invalid in @[@YES, @-1, @0.5, @"{invalid", @{}, NSNull.null]) {
            room.bridge.result = invalid;
            [room getIllusionQueueLengthWithCompletionHandler:^(NSNumber *length, NSError *error) {
                NSCAssert(!length && error, @"malformed numeric result rejects");
            }];
        }
        room.bridge.result = @"{\"__error\":{\"message\":\"UnsupportedBridgeMethod\"}}";
        [room getIllusionQueueLengthWithCompletionHandler:^(NSNumber *length, NSError *error) {
            NSCAssert(!length && [error.localizedDescription isEqual:@"UnsupportedBridgeMethod"], @"legacy error preserved");
        }];
        JoinOptions *options = [JoinOptions new];
        NSCAssert([[options json] containsString:@"false"], @"default serializes as JSON false");
        options.enableActionFrameResult = YES;
        NSCAssert([[options json] containsString:@"true"], @"opt-in serializes as JSON true");
        WhiteRoomCallbacks *receiver = [WhiteRoomCallbacks new];
        Listener *listener = [Listener new];
        receiver.delegate = listener;
        [receiver fireIllusionQueuePressure:@"{\"status\":\"session-reset\",\"generation\":2,\"length\":0}"];
        NSCAssert([listener.pressure.length isEqual:@0], @"zero preserved");
        [receiver fireIllusionQueuePressure:@"{\"status\":\"warning\",\"generation\":2,\"length\":true}"];
        NSCAssert([listener.pressure.status isEqual:@"session-reset"], @"invalid length ignored");
        [receiver fireActionQueueError:@"{\"generation\":2,\"reason\":\"future-reason\",\"message\":\"\"}"];
        NSCAssert(!listener.errorEvent.frameId && [listener.errorEvent.reason isEqual:@"future-reason"], @"optional and future values");
        [receiver fireActionFrameResult:@"{\"generation\":2,\"timestamp\":1790000000000,\"taskId\":0,\"status\":\"destroyed\",\"delivery\":\"unknown\",\"restored\":false}"];
        NSCAssert([listener.frame.taskId isEqual:@0] && [listener.frame.restored isEqual:@NO], @"zero and false preserved");
    }
}
'''.replace("DECODER", decoder).replace("QUERY_IMPL", query).replace("BOOL_LINE", bool_line)

with tempfile.TemporaryDirectory() as directory:
    file = Path(directory) / "action-queue.m"
    executable = file.with_suffix("")
    file.write_text(fixture)
    subprocess.run(["clang", "-fobjc-arc", "-framework", "Foundation", "-I", str(base), str(file), "-o", str(executable)], check=True)
    subprocess.run([str(executable)], check=True)
print("PASS iOS queue payload, public query results and boolean serialization")
