#import "FK19Services.h"
#import "FBPTrace.h"
// K37Face discards raw messages. Only allow-listed category counts may be saved.
void FBPTraceEmit(NSString *line) {}
void FBPLogRecord(BOOL ok, NSString *tag, NSString *message) { if (!ok) FK19RecordEvent("failed"); }
void FBPTraceDidFire(const char *name) { FK19RecordEvent(name); }
void FBPDiag(NSString *feature, NSString *format, ...) {}
void FBPDiagFail(NSString *feature, NSString *format, ...) { FK19RecordEvent("failed"); }
