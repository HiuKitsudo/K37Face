#import "FK19Services.h"
#import "FBPTrace.h"
// FK3VN does not record playback URLs or diagnostics to disk.
void FBPTraceEmit(NSString *line) {}
void FBPLogRecord(BOOL ok, NSString *tag, NSString *message) { if (!ok) FK19RecordEvent("failed"); }
void FBPTraceDidFire(const char *name) { FK19RecordEvent(name); }
void FBPDiag(NSString *feature, NSString *format, ...) {}
void FBPDiagFail(NSString *feature, NSString *format, ...) { FK19RecordEvent("failed"); }
