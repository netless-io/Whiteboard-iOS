"""Compile and execute the production queue event decoder and delegate delivery."""
from pathlib import Path
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
base = repo / "Whiteboard" / "Classes" / "Room"
source = (base / "WhiteRoomCallbacks.m").read_text()
decoder = source[source.index("static NSNumber *WhiteQueueInteger"):source.index("+ (WhiteRoomPhase)convertRoomPhaseFromString")]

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

int main(void) {
    @autoreleasepool {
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
'''.replace("DECODER", decoder)

with tempfile.TemporaryDirectory() as directory:
    file = Path(directory) / "action-queue.m"
    executable = file.with_suffix("")
    file.write_text(fixture)
    subprocess.run(["clang", "-fobjc-arc", "-framework", "Foundation", "-I", str(base), str(file), "-o", str(executable)], check=True)
    subprocess.run([str(executable)], check=True)
print("PASS iOS upload queue payload decoding and delegate delivery")
