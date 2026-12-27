// The notifications page, unfolded.
//
// Facebook's list ends at a "See previous notifications" row and hides rows it
// has already loaded. One boolean decides it: the collection spec either cuts
// at that row or takes the -1 no-cut-off sentinel, and the component provider
// returns nil past the cut. NO gives every loaded row a component and puts
// scroll-driven tail loading back, the state -forceLoadMoreNotifs reaches when
// the row is tapped. Reordering is FBPNotifListSort's job, not this one's.

#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <objc/runtime.h>

#import "FBPlus.h"
#import "FBPPrefs.h"
#import "FBPTrace.h"

%group FBPNotifUnfold

%hook FBNotificationPaginationManager

- (BOOL)shouldDisableTailLoadOnScroll {
	if (!FBPEnabled(FBPKeyNotifFlatList)) {
		return %orig;
	}
	BOOL original = %orig;
	if (original) {
		FBPTraceFire("notif.list.unfolded");
		FBPDiag(@"notify", @"notif list: cut-off cleared, every loaded row gets a component");
	}
	return NO;
}

%end

%end  // group FBPNotifUnfold
void FK19InstallUnfold(void) {
	static BOOL installed = NO;
	if (installed) return;

	Class manager = objc_getClass("FBNotificationPaginationManager");
	if (!manager || !class_getInstanceMethod(manager, @selector(shouldDisableTailLoadOnScroll))) {
		return;
	}

	Method method = class_getInstanceMethod(manager,@selector(shouldDisableTailLoadOnScroll));
    char type[16]={};
    method_getReturnType(method,type,sizeof type);
    if (method_getNumberOfArguments(method)!=2 || (*type!='B' && *type!='c')) return;
    installed = YES;
	%init(FBPNotifUnfold);

}
